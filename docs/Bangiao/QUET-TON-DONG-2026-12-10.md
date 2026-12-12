# QUÉT TỒN ĐỌNG — 2026-12-10

> Trả lời 2 câu của chủ dự án: **"còn bao nhiêu vấn đề tồn đọng"** và
> **"bao nhiêu prompt đang chờ agent nhận việc"**. Mọi số dưới đây **đo được**
> bằng lệnh ghi kèm — không phải ước lượng.

---

## Trả lời ngắn (3 câu)

1. **Prompt agent NHẬN ĐƯỢC NGAY = 0.** Có 20 mã ở nhóm `proposed` nhưng
   **không mã nào có thư cấp việc** trên `origin`. Cổng `hop_thu` từ chối cấp.
2. **Việc thật đang tồn không phải "viết thêm code"** — mà là **nghiệm thu**:
   90 mã đang `doing`, **102 thẻ chờ bấm thử máy thật**, **7 nhánh** đã code xong
   chưa land, **3 PR** đang mở.
3. **Cách anh nói "vô hòm thư nhận việc" hiện CHƯA đủ.** Phải có **thư cấp việc**
   trước. Quy trình đúng ở mục 5 — chỉ thêm 1 bước so với ý anh, và nó **đã có
   sẵn công cụ**.

---

## 1. Đếm theo trạng thái — đo bằng `tool/hop_thu.py --trang-thai`

```
proposed (20)   ← nhận được (nếu CÓ thư)
doing    (90)
unknown  ( 2)   ← LANG-630-01, MASCOT-LIPSYNC-001
```

Mục lục KANBAN (máy sinh):

```
314 card — 🔨 120 đang làm · 📋 32 đề xuất · 🚫 5 nghẽn · ✅ 155 đã xong
⏳ 102 card chờ nghiệm thu máy thật
```

> Hai bộ số lệch nhau (20 vs 32) **không phải lỗi**: `hop_thu` chỉ đếm mã **có
> thư hoặc có dòng AGENT-SYNC**, còn mục lục đếm **mọi thẻ** trong KANBAN. Số
> dùng để trả lời câu "bao nhiêu prompt chờ nhận" là **số của `hop_thu` = 20**,
> và trong 20 đó **0 mã có thư**.

---

## 2. Agent nhận được ngay bao nhiêu? — **0**

Đã kiểm từng mã proposed bằng `tool/hop_thu.py --xem <MÃ>` (đọc từ **origin**,
không phải worktree). **Cả 10 mã "có vẻ sẵn sàng" đều trả về "KHÔNG có thư".**

| Mã | Có code/commit? | Có thư cấp việc? | Kết luận |
|---|---|---|---|
| `READ-COLOR-004` | có (nhắc trong `b7a6a929`) | ❌ | chờ thư |
| `TTS-001-VOICE-FOLDER` | có nhánh `65d5126b` + PR #341 | ❌ | chờ nghiệm thu, không phải chờ code |
| `AI-001-CHAT-DEPTH` | có (prompt trong `d8f603f0`) | ❌ | chờ thư |
| `DICT-002-EUDIC-PARITY` | có nhánh `92c80c93` + PR #340 | ❌ | chờ nghiệm thu |
| `PIPER-SRC-001` | có (`b1a09091`) | ❌ | chờ nghiệm thu |
| `VOCAB-IMG-002` | có (`a2f5ff57`) | ❌ | chờ nghiệm thu |
| `ZIPFORMER-LANG-001` | có (`41c6c412`) | ❌ | chờ nghiệm thu |
| `AI-MODEL-002` | có nhánh `6eccfa26` | ❌ | chờ nghiệm thu |
| `NARROW-OVERFLOW-001` | có (`6e00ef85`) | ❌ | chờ nghiệm thu |
| `WEB-001-RECENT-SITES` | có (prompt trong `d8f603f0`) | ❌ | chờ thư |

**9 mã proposed CHƯA có code** (đây là "prompt còn phải làm" theo nghĩa viết code):

```
CI-DEPS-001 · MAIN-RESTORE-001 · MLKIT-GENAI-001 · READ-630-05 · READ-GRAM-001
READ-IPA-005 · SAVE-LOC-204 · XLAT-SCR-003 · XLAT-SCR-WIN-001
```

> Nhưng **9 mã này cũng chưa có thư** ⇒ vẫn không nhận được. Muốn agent làm thì
> phải cấp thư (mục 5).

---

## 3. Vấn đề tồn đọng thật — 4 nhóm

### Nhóm A — 4 LỖI KỸ THUẬT đã xác định, chưa sửa (đáng làm trước)

| Mã | Nội dung | Mức |
|---|---|---|
| `CI-DEPS-001` | `mlkit` cần Dart ≥3.12 nhưng CI ghim 3.11.5 ⇒ xung đột phụ thuộc | chặn build |
| `MAIN-RESTORE-001` | nhánh `main` không còn phản ánh bản phát hành | rủi ro |
| `READ-GRAM-001` | ngữ pháp trong tab Đọc — P1→P2→P3 tuần tự theo lệnh chủ dự án | tính năng |
| `XLAT-SCR-003` | cuộn/khung màn Dịch | giao diện |

**Đã sửa trong lượt này:** `config/ai_shared_pool` (xem mục 6).

### Nhóm B — 7 nhánh code xong, CHƯA land (đã kiểm còn trên origin)

| Nhánh | Mã việc | Quy mô | Ghi chú |
|---|---|---|---|
| `ec1978f1` | MASCOT-LIPSYNC-001 | +5443/−658 · 26 tệp | lớn nhất, trạng thái `unknown` |
| `65d5126b` | TTS-001-VOICE-FOLDER | +1675/−266 · 4 tệp | **PR #341 — 24 check đỏ** |
| `6eccfa26` | AI-MODEL-002 | +734/−62 · 2 tệp | |
| `92c80c93` | DICT-002-EUDIC-PARITY | +692/−118 · 10 tệp | **PR #340 — 24/24 xanh**, chưa land |
| `8490cea7` | PIPER-SRC-001 | +78/−27 · 4 tệp | |
| `2950fe23` | VOCAB-IMG-002 | +34 | nhỏ |
| `fcdda5a0` | ZIPFORMER-LANG-001 | +30/−12 · 1 tệp | nhỏ |

**Quyết định của anh cần:** land cái nào. `92c80c93` (PR #340) là **xanh toàn bộ
và đã được anh chốt "hướng 2"** — nhưng vẫn chưa land. Đây là chỗ dễ mất việc nhất.

### Nhóm C — 102 thẻ chờ bấm thử trên máy thật

Đây là **backlog lớn nhất và không agent nào làm hộ được**: sandbox không có
Flutter SDK, không có máy thật. Gồm cả `READ-FOCUS-003` + `READ-RESUME-002` vừa
land (cảm giác cuộn, ảnh chụp trước/sau, nút câu trên tablet).

### Nhóm D — 3 PR đang mở

```
#342  arena/660eff79-in4up   READ-FOCUS-003: Khai nhận việc qua Thư 6   ← đã lỗi thời
#341  arena/65d5126b-in4up   TTS-001-VOICE-FOLDER                        ← 24 check đỏ
#340  arena/92c80c93-in4up   DICT-002-EUDIC-PARITY                       ← 24/24 xanh
```

`#342` **nên đóng**: nội dung đã land qua đường khác (`79d6ab64`).

---

## 4. Còn mấy prompt "phải làm"? — trả lời thẳng

| Cách đếm | Số | Ý nghĩa |
|---|---|---|
| Prompt **nhận được ngay** | **0** | không mã proposed nào có thư |
| Prompt **chưa có code** | **9** | việc viết code thật sự còn lại |
| Việc **chờ nghiệm thu** (không phải viết code) | **~117** | 7 nhánh + ~102 thẻ máy thật + 3 PR |

⇒ Nói gọn: **không còn nhiều việc code mới. Cái tồn là nghiệm thu.**

---

## 5. Quy trình anh muốn — có 1 chỗ cần sửa

Anh nói: *"tôi chỉ cần nói agent hãy vô hòm thư nhận việc là được"*.

**Hiện tại chưa đủ.** Agent vào hòm thư sẽ thấy **không có thư nào** cho mã
proposed ⇒ luật "chỉ nhận khi có thư đã qua `--kiem-thu`" chặn lại. Đó là hành vi
**đúng** (đã có 3 lần agent nhận việc không có thư rồi làm trùng nhau).

**Quy trình đúng — 3 bước, thêm đúng 1 bước so với ý anh:**

```bash
# BƯỚC 1 (MỚI — anh hoặc agent tự làm, 1 lệnh): cấp thư cho mã việc
python3 tool/hop_thu.py --xuat-mau READ-COLOR-004     # in khối THƯ mẫu
#   → dán khối đó vào docs/project/HOP-THU.md, commit, push
#   (hoặc agent tự cấp nếu anh đã cho phép — xem dưới)

# BƯỚC 2 (agent): nhận việc
python3 tool/hop_thu.py --xem READ-COLOR-004          # đọc thư, kiểm CẤP VIỆC
python3 tool/hop_thu.py --nhan READ-COLOR-004 --nhanh arena/01a0251e-in4up

# BƯỚC 3 (agent): làm xong thì TỰ ĐÒI VIỆC KẾ
python3 tool/hang_doi.py        # đòi việc kế — đây là "duy trì tính liên tục"
```

**Bước 3 chính là thứ anh muốn** ("làm xong rồi đòi thêm để duy trì tính liên
tục") — **đã có sẵn** từ `HANG-DOI-001`, không cần làm thêm gì.

**Cách để anh chỉ cần nói "vô hòm thư nhận việc"** (bỏ luôn bước 1): cho phép agent
**tự cấp thư** khi anh chọn mã. Khi đó câu lệnh duy nhất của anh là:

> *"Nhận `READ-COLOR-004` đi."*

Agent sẽ tự: cấp thư → nhận → làm → `hang_doi.py` đòi việc kế → lặp cho tới khi hết.
**Nhưng cần anh đồng ý một luật:** *agent được tự cấp thư cho mã mà anh đã nêu
tên*. Nếu không đồng ý, giữ bước 1 do anh làm — an toàn hơn, chậm hơn 1 lệnh.

---

## 6. Đã sửa trong lượt này — `config/ai_shared_pool`

Anh chốt "được hãy sửa". **Sửa code, không sửa rules.**

- **Code cũ:** `docPath = 'config/ai_shared_pool/current'` — **3 đoạn (lẻ)** ⇒ SDK
  hiểu đoạn cuối là *collection* ⇒ `doc()` trả **collection reference** ⇒
  `.get()/.set()/.delete()` **ném lỗi ngay trên máy thật**. Không test nào bắt vì
  test chỉ kiểm phần parse dữ liệu.
- **Code mới:** `collectionPath = 'config'` + `docId = 'ai_shared_pool'` ⇒
  `docPath = 'config/ai_shared_pool'` — **2 đoạn, luôn chẵn**, khớp khối rules
  `match /config/ai_shared_pool` (khối "3a").
- **Chống tái phạm:** `assert` chốt bất biến "số đoạn phải chẵn" tại `_hasPlugin()`
  (chỗ duy nhất rẽ nhánh plugin/REST) + **3 test mới** trong
  `test/ai_shared_key_pool_test.dart` (12 → 15 ca).
- **Tài liệu:** `docs/great_library/FIRESTORE_RULES_OWNER_GUIDE.md` đổi từ "⚠️ có thể sai, cần
  bạn quyết" sang "✅ đã chốt".

**Hai lỗi em tự mắc trong lúc sửa — ghi lại, không giấu:**

1. Lần sửa đầu em làm theo đúng câu chữ trong guide (`'config/ai_shared_pool'` +
   `.doc('current')`) ⇒ **vẫn 3 đoạn**. Chính cái `assert` em vừa viết bắt được.
2. Em đã viết một test khẳng định *"mọi mẫu `match` phải CHẴN đoạn"* — **SAI**:
   `{document=**}` là wildcard **đệ quy** nên `/users/{uid}/{document=**}` hợp lệ
   với 3 đoạn. Đã xoá test đó và sửa lại câu chữ.

---

## 7. Việc em đề nghị làm tiếp (theo thứ tự)

1. **Land PR #340** (`92c80c93`, DICT-002) — xanh 24/24, anh đã chốt hướng 2.
2. **Đóng PR #342** — đã lỗi thời, nội dung land rồi.
3. **Cấp thư cho `CI-DEPS-001`** — đang chặn build thật.
4. Rồi mới tới `READ-COLOR-004` / `READ-GRAM-001`.

Em **dừng ở đây**, không tự nhận việc nào trong 9 mã trên, vì chưa có thư —
đúng luật. Anh chọn mã nào thì em cấp thư và làm ngay.
