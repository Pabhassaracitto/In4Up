# I4U × Nobel · g = λ · n · ln(γ)

> **HUB — tư liệu lịch sử để thảo luận, không phải quyết định hoặc đặc tả triển khai.** Nguồn #357 `dd8657c1`. Các số liệu, liên kết và câu tự nhận đã được duyệt trong bản gốc bên dưới có thể cũ hoặc chưa được xác minh. Quyết định hiện hành: **giữ Home và thứ tự tab**, không tự đổi thiết kế. 28 ca NFC là mô phỏng Python, không phải test Dart; A/B/C chưa quyết. Không cấp việc, không cấp ADR, không chấp nhận công thức chỉ vì nhập tư liệu. PDF và ảnh slide là nguyên bản lịch sử và không tự mang cảnh báo này khi tách riêng.

> ⚠️ **BẢN ĐỀ XUẤT ĐỂ THẢO LUẬN — KHÔNG PHẢI QUYẾT ĐỊNH ĐÃ DUYỆT.**
> Bộ trình bày này trình bày một **mô hình/ẩn dụ thiết kế**, không đo mức hiểu của người học.
> Công thức chưa được Owner duyệt; không suy ra ADR/tab đã được chốt.
> Số NFC (14 thường + 14 HOA = 28) là **mô phỏng Python**, không phải test Dart.

### Sơ đồ chuyển hóa cho In4Up — bản đọc dạng văn bản
*Chưa code. Chỉ phô bày điều chưa hay khó thấy — để thấy quả ngọt tương lai thì hiện tại mới vui vẻ đổ mồ hôi gieo trồng.*

---

## Công thức gốc

```
g = λ  ×  n  ×  ln(γ)
```

| Biến | Nghĩa (Nobel) | Nghĩa (Dhamma) | Nghĩa trong In4Up |
|---|---|---|---|
| **λ** | Xác suất đổi mới · Useful Knowledge + môi trường mở | Tuệ căn · Chánh niệm | **Chất lượng tính năng + tri thức nền** |
| **n** | Lực lượng người đổi mới · vốn con người | Tinh tấn | **Giờ deep work thật · KnowledgeUnit được nuôi** |
| **ln(γ)** | Độ lớn bước nhảy · phá hủy sáng tạo | Buông xả | **Dám xóa tính năng · giúp user buông bỏ** |
| **g** | Tăng trưởng dài hạn | Giải thoát | **Người học thực sự tiến bộ** |

> **Phép NHÂN, không phải phép CỘNG.** Bất kỳ biến nào = 0 → g = 0, dù hai biến kia cao đến đâu.

---

## 1. Điều chưa hay khó thấy — In4Up hôm nay

**Số liệu thật từ repo:** 476.069 dòng code · 1.131 file Dart · 306 thẻ Kanban · **117 thẻ đang làm dở** · 7 chế độ Studio.

```
n rất lớn  ████████░░  8/10   (nhiều module, nhiều tính năng, nhiều thẻ)
λ phân tán █████░░░░░  5/10   (tri thức mạnh nhưng chia silo)
γ thấp     ██░░░░░░░░  2/10   (rất khó xóa, rất khó buông)
─────────────────────────────
g có nguy cơ → 0              (zombie hóa)
```

### Hai viễn cảnh

| | 🧟 Hôm nay — Zombie hóa | 🌱 Tương lai — Quả ngọt |
|---|---|---|
| Nhịp làm việc | Họp nhiều, quyết định ít — 117 thẻ in-flight | Ít tính năng, sâu — 1 vòng Văn-Tư-Tu trọn vẹn |
| Phản ứng cái mới | *"Trước giờ làm vậy có sao đâu?"* | Mỗi tính năng qua **bài kiểm λ** |
| Với cái cũ | Bơm tài nguyên "cứu" tính năng chết | Dám phá sản lành mạnh, giải phóng ln(γ) |
| Kết quả | Streak ảo, không tiến bộ thật | Tiến bộ thật, không cần khoe |

### Ba bẫy quốc gia → ba bẫy app

| Bẫy | Ở quốc gia | Ở In4Up |
|---|---|---|
| **1. Cứu zombie** | Bơm tiền giữ công ty cũ sống → không ai dám làm mới | Giữ tính năng cũ vì "đã làm rồi", dù không ai dùng sâu |
| **2. Độc quyền** | Tập đoàn lớn mua/chặn startup → γ bị triệt tiêu | Một tính năng lớn nuốt hết tài nguyên, triệt tiêu ý tưởng nhỏ |
| **3. Bảo hộ quá mức** | Sợ cạnh tranh → dựng tường → λ không được thử thách | Sợ mở ra ngoài, chỉ làm trong nhà → chất lượng đổi mới suy giảm |

---

## 2. Quả ngọt — khi cả ba biến cùng cao

```
λ cao  ──→  n lớn  ──→  γ dũng cảm  ──→  g BÙNG NỔ
```

Mokyr: quốc gia nào giữ được **λ cao + n lớn + γ dũng cảm** sẽ dẫn đầu kỷ nguyên AI — không phải quốc gia nhiều tiền nhất.
Tương tự: app nào giữ được ba biến này sẽ dẫn đầu — không phải app nhiều tính năng nhất.

---

## 3. Sơ đồ chuyển hóa — 3 biến, 3 chiến lược

| Biến | Quốc gia khỏe | In4Up chuyển hóa | Hành động gieo trồng |
|---|---|---|---|
| **λ**<br>Chất lượng | Giáo dục tự do, học thuật mở | Chất lượng tính năng + tri thức nền<br>`KnowledgeUnit · Evidence · Attention Score · Tipiṭaka · IPA/CEFR` | • Bài kiểm λ cho mọi tính năng<br>• Xây Văn-Tư-Tu pipeline<br>• Mở Great Library / cộng đồng |
| **n**<br>Lượng | Nhiều người làm R&D | Deep work thật, không phải n ảo<br>`Giờ tinh tấn · KnowledgeUnit được nuôi · Review thật` | • Cắt 117 → ~20 lõi<br>• Đếm deep work, không đếm streak ảo<br>• 1 giờ sâu > 10 giờ lướt |
| **ln(γ)**<br>Nhảy vọt | Dám đổi mô hình lớn | Dám xóa + giúp user buông bỏ<br>`Phá sản lành mạnh · Calm Bento · 1 CTA` | • Zombie Audit định kỳ<br>• Cho phép xóa tính năng<br>• Thiết kế "buông thói quen cũ" |

### Vòng lặp phá hủy sáng tạo

```
NHẬN RA          DŨNG CẢM         GIẢI PHÓNG        XÂY MỚI
cũ lỗi thời  →   cho phá sản  →   thời gian,    →   tính năng
                                   năng lượng        /thói quen mới
     ↑                                                    │
     └────────────────────────────────────────────────────┘
              (vòng lặp tiếp theo — không dừng)
```

Ví dụ: Bỏ mạng xã hội 2h → Đọc sách chuyên sâu → Tư duy sâu hơn (γ đạt được).

---

## 4. Văn · Tư · Tu = pipeline, không phải 7 silo

Tri thức nền của Mokyr = **Văn-Tư-Tu** trong Phật giáo. Tri thức không có môi trường cởi mở = chết. Pháp không có thiện tri thức = khó tăng trưởng.

```
┌──────────────┐      ┌──────────────┐      ┌──────────────┐
│    VĂN       │ ───→ │    TƯ        │ ───→ │    TU        │
│ Suta-maya    │      │ Cintā-maya   │      │ Bhāvanā-maya │
│              │      │              │      │              │
│ Thu nhận     │      │ Tiêu hóa,    │      │ Biến thành   │
│ tri thức nền │      │ kết nối      │      │ tuệ thật     │
│              │      │              │      │              │
│ ĐỌC·NGHE·XEM │      │ HIỂU·VIẾT    │      │ NÓI·NHỚ      │
│ PDF/Web/     │      │ Write Studio │      │ Shadowing    │
│ Tipiṭaka/OCR │      │ Tóm tắt      │      │ SM-2/FSRS    │
│ Dictionary   │      │ Kết nối mới↔cũ│     │ Thuộc lòng   │
│              │      │              │      │              │
│ → Knowledge  │      │ → Attention  │      │ → g          │
│   Unit +     │      │   Score      │      │   Giải thoát │
│   Evidence   │      │              │      │              │
└──────────────┘      └──────────────┘      └──────────────┘
       ↑                                            │
       └────────────────────────────────────────────┘
        Tu xong lại Văn ở tầng cao hơn — vòng lặp
```

| Tầng | λ / n / γ | Ý nghĩa |
|---|---|---|
| **Văn** | Nuôi λ | Tần suất tiếp xúc tri thức mới |
| **Tư** | Lọc λ | Chất lượng tiêu hóa — không phải đọc bao nhiêu mà hiểu bao sâu |
| **Tu** | Nhân γ | Biến hiểu biết thành hành trì — bước nhảy thật |

---

## 5. Cách hiển thị — Home thành "Gương soi g"

Calm Bento + Progressive Disclosure = buông xả trong thiết kế. Mỗi vùng nhìn chỉ 1 CTA chính.

```
┌─────────────────────────────────┐
│  Chào bạn 🙏          [g hôm nay]│
│  Tiếp tục học — dữ liệu thật     │
│ ┌─────────────────────────────┐ │
│ │  g của bạn              7.2 │ │
│ │                             │ │
│ │  λ Chất lượng tỉnh thức 7/10│ │
│ │  ███████░░░                 │ │
│ │  n Tinh tấn thực chất   8/10│ │
│ │  ████████░░                 │ │
│ │  γ Buông bỏ hôm nay     4/10│ │
│ │  ████░░░░░░                 │ │
│ │                             │ │
│ │ → n rất tốt, nhưng λ thấp   │ │
│ │   (học chiếu lệ). Thử 1 ý   │ │
│ │   tưởng hoàn toàn mới.      │ │
│ └─────────────────────────────┘ │
│ ┌─────────────────────────────┐ │
│ │ ▶ Tiếp tục: Nghe 0.3× · 12p │ │  ← 1 CTA chính
│ └─────────────────────────────┘ │
│  [📖 Đọc] [🎧 Nghe]             │
│  [🎙️ Nói] [🌱 Nhớ]              │
│        ••• Thêm                 │  ← gom Bottom Sheet
└─────────────────────────────────┘
```

### Nguyên tắc hiển thị

| Nguyên tắc | Ý nghĩa | Ví dụ |
|---|---|---|
| **1 CTA chính** | Buông xả trong UI | "Tiếp tục học" nổi bật, còn lại vào `•••` |
| **Không khoe n ảo** | Chống zombie tâm linh | Không khoe streak lướt; khoe Attention Score |
| **7 mode = 1 vòng** | Văn-Tư-Tu, không silo | Đọc → Hiểu → Nói/Nhớ là 1 vòng |
| **Zombie Detector** | Cảnh báo hai phía | App: feature 30 ngày không dùng sâu → phá sản<br>User: "ngồi đúng giờ nhưng tâm không tiến" → tăng λ |

---

## 6. Zombie Detector — dấu hiệu và cách cứu

### 🧟 Zombie tâm linh (người tu / người học)

- [ ] Ngồi thiền đúng giờ nhưng tâm không tiến
- [ ] Thuộc lòng giáo lý nhưng phiền não không giảm
- [ ] Phán xét người khác không đúng pháp "của mình"
- [ ] Bám vào Thầy / pháp môn như bám tập đoàn độc quyền
- [ ] Sợ tiếp xúc pháp môn khác vì sợ "bị loạn"
- [ ] **n cao (tu nhiều giờ) nhưng λ = 0 (không tuệ mới)**

### ✅ Giải pháp

> **Không thêm n. Mà tăng λ và dũng cảm γ.**
> Không thêm giờ tu / tính năng. Tăng chất lượng tỉnh thức. Buông những gì đang kìm hãm.
> *Tinh tấn không tuệ dẫn đường = khổ công vô ích.*

### Lưu đồ duyệt tính năng

```
[TÍNH NĂNG MỚI?] → [CÓ TẠO HIỂU SÂU?] → CÓ  → [GIỮ LẠI · nuôi dưỡng sâu]
                        │
                        └─ KHÔNG ─→ [PHÁ SẢN · giải phóng ln(γ)]
```

---

## 7. Lộ trình gieo trồng — 3 giai đoạn

### 🌱 Giai đoạn 1 · Xây nền (tăng n)

- Giữ giới nghiêm mật = tạo môi trường ổn định (code quality, CI xanh)
- Học Giáo Pháp có hệ thống = tri thức nền Mokyr (Knowledge schema)
- Thân cận thiện tri thức = tăng λ từ bên ngoài (cộng đồng, Great Library)
- 🌱 *Gieo: Ít nhưng chắc. Nền không vững, nhà không bền.*

### 🌿 Giai đoạn 2 · Khai mở (tăng λ)

- Thiền định có hướng dẫn = tăng xác suất đột phá (guided path)
- Quán chiếu thực hành = kết nối Văn-Tư-Tu (Attention Score)
- Thử thách tư duy = không đóng khung pháp hành / tính năng
- 🌿 *Nảy mầm: Chất lượng tỉnh thức tăng, hiểu sâu bắt đầu.*

### 🌳 Giai đoạn 3 · Nhảy vọt (tăng γ)

- Buông chấp vào kết quả thiền / điểm số
- Buông chấp vào danh xưng "người tu" / "người học giỏi"
- Buông chấp vào "pháp môn / tính năng của tôi đúng nhất"
- Để tâm phá hủy sáng tạo chính nó
- 🌳 *Gặt hái: ln(γ) → lớn, g bùng nổ. Quả ngọt.*

### Thực hành hằng ngày

| | Tăng λ — Mỗi sáng | Tăng n — Mỗi ngày | Tăng γ — Mỗi tuần |
|---|---|---|---|
| **Việc** | □ Đọc 1 ý tưởng mới khác lĩnh vực<br>□ Đặt 1 câu hỏi chưa có đáp án<br>□ Gặp 1 người tư duy khác | □ Khóa 1h deep work không gián đoạn<br>□ Ghi chép (tri thức nền)<br>□ Kết nối kiến thức mới ↔ cũ | □ Xác định 1 thói quen kìm hãm<br>□ Thử 1 điều khác hoàn toàn<br>□ Đánh giá: gì cần "phá sản"? |

---

## 8. Nghịch lý cao nhất

> Kinh tế học: *Muốn tăng trưởng, phải chấp nhận phá hủy.*
> Dhamma: *Muốn giải thoát, phải buông cả con đường giải thoát.*

| Bậc | Buông gì | γ |
|---|---|---|
| Thấp | Thói quen xấu | nhỏ |
| Trung | Bản sắc cũ | trung |
| Cao | Chấp thủ vào ngã | lớn |
| Tối cao | Cả người phá hủy | ln γ → ∞ |

→ Đây là điểm kinh tế học dừng lại, Dhamma đi xa hơn.

---

## 9. Nguyên lý là chủ — kỹ thuật là phụ (ẩn dụ bóng đá)

> *"Nguyên lý như là bóng vào gôn. Kỹ thuật: dùng chân, mình, đầu, lừa, chuyền, nhiều người — cũng chỉ để phục vụ 1 mục đích là ghi bàn. Vậy Ronaldo hay Messi như là nhân vật chủ đạo, còn cầu thủ dở như điện trở."*

### Cái gôn không phải "nhiều bàn thắng" — mà là "bóng vào lưới"

| Trong bóng đá | Trong In4Up | Biến |
|---|---|---|
| **GÔN** — bất biến | Học phải **đổi trạng thái hiểu biết**. Không đổi = không bàn thắng | γ (và g) |
| **ĐƯỜNG ĐI** — khả biến | Chân, đầu, lừa, chuyền ↔ 7 mode, 31 module, AI, UI, ngôn ngữ | n, λ |
| **ĐIỆN TRỞ** — hao phí | Có công mà không có bàn: chạy nhiều, chuyền đẹp, không hướng gôn | η (hao phí) |
| **HLV** — người đặt gôn | AGENTS.md: luật thì khóa, cách thì mở | thể chế |

### Ronaldo ≠ Messi, cùng một cái gôn

- **Ronaldo:** sút xa · không chiến · thể lực · dứt điểm một chạm → kỹ thuật thể chất và không gian
- **Messi:** rê bóng · chuyền khe · góc hẹp · nhịp độ → kỹ thuật thăng bằng và thời điểm

Hai bộ kỹ thuật khác nhau, cùng một cái gôn. **Bắt chước kỹ thuật của một ngôi sao không tạo ra ngôi sao.** Hiểu cái gôn mới tạo ra người biết ghi bàn.

> Ngôi sao không phải người có **nhiều kỹ thuật nhất** — mà là người kỹ thuật nào cũng **quy về gôn**.

**Nghịch lý đội bóng:** 11 người hiểu gôn, chơi đơn giản, thắng 1 ngôi sao + 10 người đi dạo giữa sân.

### Điện trở không phải "người dở"

Điện trở thường **không phải người kém năng lực**. Nó là:
- người giỏi bị đặt sai vị trí
- kỹ thuật đúng bị dùng sai lúc
- hoặc một bước quy trình mắc vào dòng chảy

Điện trở không tạo bàn thắng — **nó tạo nhiệt**. Và điện trở không nằm trong công thức cũ, nó ăn vào `n` trước khi `n` kịp thành bàn thắng.

### Công thức đầy đủ hơn

```
g = η × λ × n × ln(γ)

η = phần năng lượng thật sự chuyển thành bàn thắng
η = 1 − điện trở
```

### Năm điện trở đang mắc trong mạch In4Up

| # | Điện trở | Vì sao hao phí |
|---|---|---|
| R1 | 9 lựa chọn trước khi bắt đầu nghe | ma sát quyết định: mỗi bước chọn là một lần mất đà |
| R2 | Streak và huy hiệu khoe hoạt động | thưởng cho việc mở app, không thưởng cho việc hiểu sâu |
| R3 | 117 thẻ in-flight | mỗi thẻ là một lần đổi ngữ cảnh; đổi ngữ cảnh là điện trở |
| R4 | Chờ khởi động AI / nạp model | ma sát kỹ thuật: người học rời đi trong 3 giây |
| R5 | Tính năng báo "đã học" nhưng không đổi trạng thái | nhiệt thuần: số đẹp lên, tuệ không lên |

### Thay vì khoe thời gian — đo η

```
30 phút mở app  →  12 phút thành tuệ      η = 40%

Nghe / đọc sâu thật      12 phút   ████████
Lướt chọn, phân vân      12 phút   ████████
Ma sát kỹ thuật, chờ      6 phút   ████
```

> Bớt 1 bước chọn: η 40% → 55%
> = +4,5 phút thành tuệ mỗi phiên, **không thêm giờ học**.

### Đòn bẩy rẻ nhất

Tăng `n` 10% rất khó. Giảm điện trở 30% thì dễ — mà η nhân thẳng vào g.

- Sửa **một bước chọn** = tăng g cho mọi người dùng, mọi ngày, mãi mãi.
- Thêm **một tính năng** = tăng g cho một nhóm nhỏ, có thể.

---

## 10. Vì sao điều này là "chính-phụ" chứ không phải "ngang hàng"

Công thức cũ chỉ có **ba biến** λ, n, γ. Nhưng nó ngầm giả định **η = 1** — rằng mọi nỗ lực đều chuyển thành bàn thắng.

Thực tế thì không. Và đây chính là điểm mà ẩn dụ bóng đá làm rõ:

| | Kỹ thuật (phụ) | Nguyên lý (chủ) |
|---|---|---|
| Câu hỏi | *Làm thế nào?* | *Để làm gì?* |
| Tính chất | Khả biến, học được, bắt chước được | Bất biến, phải hiểu mới có |
| Số lượng | Vô số | Một |
| Nếu thiếu | Vẫn có thể thắng bằng cách đơn giản | Không bao giờ có bàn thắng |

**Hệ quả cho In4Up:**
- Đừng hỏi "thêm kỹ thuật gì?" → hỏi "kỹ thuật này có quy về gôn không?"
- Đừng hỏi "ai giỏi nhất?" → hỏi "ai hiểu gôn nhất?"
- Đừng hỏi "làm sao để chạy nhiều hơn?" → hỏi "điện trở nào đang ăn mất n?"

> **Kết luận:** Nguyên lý là cái gôn. Kỹ thuật chỉ là đường đi. Ngôi sao là người mọi đường đi đều quy về gôn. Điện trở là chỗ năng lượng biến thành nhiệt. Và việc của In4Up không phải là dạy thêm kỹ thuật — mà là **đặt cái gôn cho rõ, rồi dẹp điện trở trên đường tới đó**.

---

## 11. Đo η theo mode — mode nào tạo bàn thắng

> Ước lượng ban đầu. **Con số thật phải đo** bằng 3 bộ đếm, không phải cảm tính.

| Mode | Vào | Ra — trạng thái đổi | η |
|---|---|---|---|
| **Nhớ** | item đã học | recall đúng, interval SRS đổi | **78%** — bằng chứng cứng |
| Viết | ý trong đầu | câu đúng ngữ pháp, sửa lỗi | 65% — tốt nhất |
| Nói | âm mẫu | âm vị đúng lên, điểm shadowing đổi | 60% — tốt |
| Đọc | chữ · PDF · web | hiểu nghĩa + từ mới vào KnowledgeUnit | 55% — tốt |
| Nghe | audio | nghe ra âm + nghĩa, mốc câu giữ được | 50% — tốt |
| Hiểu | đoạn văn | giải thích lại được bằng lời mình | 45% — trung bình |
| **Xem** | video | hiểu ngữ cảnh | **32% — dễ thành nhiệt nhất** |

**Vì sao Nhớ cao nhất:** trạng thái đổi có bằng chứng cứng — recall sai là biết ngay.
**Vì sao Xem thấp nhất:** xem không để lại dấu vết nào.

### Ba bộ đếm để đo η thật

| # | Bộ đếm | Định nghĩa |
|---|---|---|
| 1 | Giờ mở app | tổng thời gian phiên |
| 2 | Giờ có tương tác | có chạm, có trả lời, có sửa |
| 3 | Số lần trạng thái đổi | KnowledgeUnit · interval SRS · điểm âm vị |

```
η = (2) ÷ (1)
```

`(3)` là bằng chứng không cãi được. **Nếu (3) = 0, mode đó đang tạo nhiệt** dù (1) rất đẹp.

### Cách đọc η theo từng mode

```
g = Σ ( η_mode × n_mode ) × λ × ln(γ)
```

Mỗi mode có η riêng. **Không thể lấy trung bình** — trong ngoặc là phép **cộng**, ngoài ngoặc là phép **nhân**.

> Đây là chỗ In4Up hay nhầm: gộp 7 mode thành "tổng thời gian học" là **san phẳng η** — và san phẳng η là tự lừa mình.

**Kết luận ưu tiên:** Nhớ và Viết là hai mode đáng đầu tư nhất. Xem là mode cần cảnh báo nhất — nó dễ tạo cảm giác đã học.

---

## 12. Giao diện Home — 7 lựa chọn không phải vấn đề của icon

> *"Hay Home con mắt cái tai não 'biểu tượng nhớ' — vì người phản ứng với hình ảnh nhanh hơn với chữ."* — owner

**Nhận xét đó đúng, và cũng chỉ ra giới hạn của nó:**

| Khi nào hình thắng | Khi nào hình thua |
|---|---|
| nhận ra **một** biểu tượng quen | phải **chọn** giữa 7 biểu tượng trừu tượng |
| đã quen app (>1 tuần) | người mới, chưa biết nghĩa |
| làm điểm nhấn cho **một** hành động | 7 hành động ngang hàng |

⇒ Câu hỏi đúng không phải *"chữ hay hình"*, mà là ***"bao nhiêu cửa"***.

### Ba phương án

| | **A** — giữ 5 tab chữ | **B** — 3 pha *chữ + icon* | **C** — 7 biểu tượng thuần |
|---|---|---|---|
| Số cửa | 5 | **3** | 7 |
| Dạy được Văn–Tư–Tu | ✕ | ✓ | ✕ |
| Người mới đoán được | ✓ | ✓ | ✕ |
| Quét nhanh khi đã quen | vừa | ✓ | nhanh nhất |
| Rủi ro | 5 lần phân vân | 1 lần làm quen | 7 hình lẫn nhau |

### Quyết định đề xuất: **B làm xương sống, C làm thịt**

- **3 pha bằng chữ:** IN · 4 · UP
- **Biểu tượng đặt bên trong từng pha** — nơi chỉ có 2–3 lựa chọn nên không va nhau
- Mắt · tai · não · biểu tượng nhớ **không bị bỏ** — chúng thành icon của từng mode **bên trong** pha

> Khi số cửa giảm từ 7 xuống 3, **cả chữ và hình đều thắng**. Đó là γ áp vào UI: bỏ bớt để cả hai cùng chạy được.

> ⚠️ **Lưu ý governance:** gộp **điều hướng** ≠ gộp **điểm**. Ba skill SM-2 Hiểu–Nghe–Đọc vẫn **tách riêng tuyệt đối** theo `AGENTS.md`.

---

## 13. In4Up đọc như một pipeline: IN → 4 → UP

Tên app đã là kiến trúc.

```
        IN                   4                   UP
   ┌──────────┐        ┌──────────┐        ┌──────────┐
   │   VĂN    │  ───▶  │    TƯ    │  ───▶  │    TU    │
   │ đầu vào  │        │ xử lý    │        │ đầu ra   │
   ├──────────┤        ├──────────┤        ├──────────┤
   │Đọc Nghe  │        │Là gì?    │        │Nói Viết  │
   │Xem       │        │Nghĩa gì? │        │Nhớ       │
   │PDF Web   │        │Dùng sao? │        │recall    │
   │OCR Ảnh   │        │Nhớ bằng? │        │η · g tăng│
   └──────────┘        └──────────┘        └──────────┘
    thu nhận             xử lý              nâng lên
```

### Văn–Tư–Tu = đầu vào – xử lý – đầu ra, nhưng chặt hơn

| | IPO thông thường | Văn–Tư–Tu |
|---|---|---|
| Đầu ra | sản phẩm / dữ liệu biến đổi | **trạng thái hiểu biết của chính người học** |
| Vòng lặp | tuyến tính | **xoáy ốc** — Tu xong lại Văn ở tầng cao hơn |
| Thước đo | có/không có output | **có đổi trạng thái hay không** (đây là gôn) |
| Nếu thiếu | vẫn có thể có output rỗng | **không có bàn thắng** |

> IPO mô tả **dòng chảy**. Văn–Tư–Tu mô tả **dòng chảy + điều kiện thành công**. Đó là lý do `g` cần `γ` và `η`, không chỉ cần đầu ra tồn tại.

### Bốn câu hỏi của pha "4"

Thiếu một câu là mắt đã đọc mà chưa có gì đi vào:

1. **Là gì?** → nhận dạng (âm, chữ, hình)
2. **Nghĩa gì?** → hiểu
3. **Dùng sao?** → ứng dụng, ví dụ, ngữ cảnh
4. **Nhớ bằng gì?** → neo (hình ảnh, câu chuyện, vị trí, âm thanh)

> Pha "4" là nơi **dễ tạo nhiệt nhất** vì ba câu đầu có thể trả lời bằng cách xem — chỉ câu 4 buộc phải làm.

### Ánh xạ với điều hướng hiện tại (không đổi hành vi)

| Tab hiện tại | Thuộc pha | Ghi chú |
|---|---|---|
| Đọc | IN — Văn | giữ nguyên |
| Nghe | IN — Văn | giữ nguyên |
| Hiểu | 4 — Tư | nơi bốn câu hỏi diễn ra |
| Nhớ | UP — Tu | bằng chứng cứng: recall + interval |
| **Home** | **gương soi g** | **không phải một pha — đứng ngoài vòng** |

---

## 14. 8 chánh đạo → 3 khâu + 4 nền

> *"8 chánh đạo được gom thành 3: đầu vào chánh kiến, xử lý tư, đầu ra ngữ và nghiệp. Còn tấn, niệm, định là support cho 3 khâu trước."* — owner

Cách gom này trùng **tam học** (tisikkhā) trong kinh điển — tuệ · giới · định — và chỉ thiếu một chi: **chánh mạng**.

### Ba khâu — xứng đáng có cửa

| Khâu | Chi | Cửa | Vòi (mode) |
|---|---|---|---|
| **VÀO** | Chánh kiến | mắt + tai | Đọc · Xem · Nghe |
| **XỬ LÝ** | Chánh tư duy | ý | Hiểu — 4 câu hỏi |
| **RA** | Chánh ngữ · Chánh nghiệp | khẩu + thân + ý | Nói · Viết · Nhớ |

### Bốn nền — không làm cửa

| Chi | Là gì | Ở In4Up | Vì sao không làm tab |
|---|---|---|---|
| **Chánh mạng** | môi trường sống đúng | thư viện, cộng đồng, **không nghiện hoá** | nghiện hoá là bán chi này để lấy số |
| **Chánh tấn** | nhịp bền | nhịp học, **không streak ảo** | streak là tấn giả — chạy vì lửa, không vì đường |
| **Chánh niệm** | biết mình đang làm gì | Attention Score | là **chất lượng ánh sáng**, không phải căn phòng |
| **Chánh định** | một việc một lúc | tập trung, không 7 tab | là điều kiện của cả ba khâu, không phải một khâu |

> Nếu dựng cửa cho bốn nền, người học sẽ **đứng ở cửa thay vì bước đi** — và nav bắt đầu trỗi ngay từ đó.

### Ba cấp

```
tầng 1   CỬA VÀO     mắt · tai · ý           ← nav
tầng 2   MODE        Đọc · Xem · Nghe ...     ← trong cửa
tầng 3   NGUỒN       PDF · Web · Ảnh · Video  ← không bao giờ là nav
```

---

## 15. Giải nỗi băng khoăng "đã đọc mà còn xem"

> *"Nếu tab là con mắt thì tab phụ có thể đọc hay xem và không bị trỗi như trước đây đã đọc mà còn xem."* — owner

### Chẩn đoán

**Trỗi không xảy ra vì có nhiều lựa chọn. Nó xảy ra vì hai thứ khác bản chất bị đặt cùng một tầng.**

| Mode | Cửa | Đầu ra | Kết luận |
|---|---|---|---|
| Đọc | mắt | hiểu + KnowledgeUnit | cùng cửa, cùng đầu ra → **anh em ruột** |
| Xem | mắt | hiểu | cùng cửa, cùng đầu ra → **đứng cạnh không trỗi** |
| Đọc vs Nhớ | mắt vs ý | hiểu vs recall | khác cửa, khác đầu ra → **phải khác tầng** |

### Ba quy tắc

1. **Một mode = một đầu ra, không phải một đầu vào.** Đọc và Xem cùng cửa, cùng đầu ra ⇒ anh em ruột, không trỗi.
2. **Cùng cấp chỉ khi cùng bản chất.** Khác bản chất thì phải khác tầng.
3. **Cái gì hỗ trợ thì không làm tab.** Tấn · Niệm · Định là **lớp nền**, không phải đích đến.

### Vì sao tối ưu theo triết lý

| | Cách cũ | 3 pha + nền |
|---|---|---|
| Câu hỏi khi mở app | "học cái nào?" | "hôm nay có nguồn nào?" |
| Lựa chọn cùng lúc | 5 tab + 9 chip | 3 pha + 2–3 mode |
| Trỗi | có | không |
| Nền | thành tab ⇒ đứng ở cửa | thành ánh sáng ⇒ bước đi |
| η | thấp vì phân vân | cao vì một việc một lúc |

> Đây là **chánh định áp vào UI**: một việc một lúc, và lớp nền không được đòi hỏi sự chú ý.

### Bản mẫu bấm thử

```
docs/visual/prototype/index.html
```

Chạy: `python3 -m http.server 8090 --bind 0.0.0.0 --directory docs/visual/prototype`

Hai bộ đếm trong bản mẫu:
- **Số lựa chọn cùng lúc** — chỗ "trỗi" sinh ra
- **Số lần chạm để bắt đầu** — hao phí thật

> ⚠️ Con số là của bản mẫu, không phải của app hiện tại. Số thật phải chạy `NOBEL-ETA-001`.

---

## 16. Quạt gấp — bốn nền ẩn hiện linh hoạt

> *"Chúng là support cho 3 cái vào xử lý ra, nên như cái quạt gấp gọn khi không cần nhưng bung khi cần."* — owner

```
┌─────────────────────────────────────────┐
│  ✧  lớp nền · không phải cửa        ⌄   │  ← gấp: 1 dòng, im lặng
├─────────────────────────────────────────┤
│  ◇  Chánh tấn     nhịp bền, không streak │  ← bung: 4 dòng
│  ◉  Chánh niệm    Attention Score        │
│  ◈  Chánh định    một việc một lúc       │
│  ⌂  Chánh mạng    không nghiện hoá       │
└─────────────────────────────────────────┘
```

### Ba ràng buộc để nó không phản bội chính nó

| Ràng buộc | Vì sao |
|---|---|
| **Mặc định gấp** | bung sẵn = cửa thứ tư — đúng thứ D8 cấm |
| **Không badge, không số đỏ** | badge là cách biến nền thành cửa mà vẫn nói "tôi không phải cửa" |
| **Trạng thái nhớ nhưng KHÔNG tự bung** | tự bung = giành chú ý = phá chánh định |

> **Gấp lại chính là định.** Đây là ràng buộc kỹ thuật, không phải ẩn dụ.

---

## 17. Chánh mạng là cam kết kiểm được

| # | Cam kết | Cách kiểm |
|---|---|---|
| 1 | Không infinite scroll | mọi danh sách có điểm dừng nhìn thấy được |
| 2 | Không streak phạt | bỏ một ngày không mất gì |
| 3 | Không thông báo gây lo | nhắc học phải kèm nội dung |
| 4 | Vi phạm phải có test bắt | cam kết không cổng = cam kết rỗng |

### An toàn dữ liệu — bốn tầng

| Tầng | Nghĩa | Kiểm bằng |
|---|---|---|
| Mất máy | dữ liệu không mất | export/import thử định kỳ |
| Mất app | xoá app không mất dữ liệu | reinstall test + sync |
| Mất mạng | offline vẫn đủ chức năng | chạy máy bay một tuần |
| Mất niềm tin | không gửi gì lên cloud khi chưa cho phép | BYOK + nhật ký mạng |

> 🚨 **Rủi ro lớn nhất không phải hack — mà là mất máy.** In4Up offline-first bảo vệ dữ liệu khỏi cloud, nhưng không bảo vệ khỏi mất thiết bị. Mất điện thoại = mất KnowledgeUnit + lịch sử ôn + interval SRS. Đây là **điện trở lớn nhất chưa được đo** — nó không làm g giảm từ từ, nó làm g về 0 trong một lần.

---

## 18. Gộp tool của Nhớ — gộp cửa, không gộp engine

| Engine | Phạm vi | Thuật toán | Quy mô | Nav |
|---|---|---|---|---|
| `memory_mode/` | NHỚ · từ vựng | **SM-2** | 9.541 dòng · 34 file | tab NHỚ |
| `learn_by_heart/` | NHỚ · bài kinh | **FSRS** | 10.751 dòng · 37 file | hub riêng |
| `lib/knowledge/` | lớp dưới | ReviewEvent | 6.868 dòng · 36 file | không UI |

**27.160 dòng** và **ba đồng hồ**. Cùng một người, ba câu trả lời cho "hôm nay ôn gì?".

> Đây là trỗi ở **tầng dữ liệu** — nguy hiểm hơn trỗi tầng nav vì người dùng **không nhìn thấy để tránh**.

### Ba việc, theo thứ tự

1. **GIỮ engine.** SM-2 tối ưu độ bền ký ức; FSRS tối ưu tái hiện nguyên văn. Gộp = mất đặc tính + vi phạm golden rule #2.
2. **MỘT CỬA.** Dưới pha UP chỉ còn một chỗ vào ôn tập, chia hai thẻ *Từ vựng (SM-2)* / *Bài kinh (FSRS)*.
3. **MỘT ĐỒNG HỒ.** Một con số "đến hạn hôm nay" trên tab; chi tiết trong pha UP có nhãn engine.

### Giảm cụ thể

| Hiện tại | Đề nghị | Lợi |
|---|---|---|
| 3 chế độ xem | mặc định một, đổi ở Cài đặt | giảm 1 quyết định |
| 5 hành động/bài | "Ôn" là mặc định khi chạm bài | giảm 1 bước |
| **16 icon** thanh trên | gom còn **4**: ôn · thêm · sắp xếp · cài đặt | giảm 12 mục |
| 3 con số đến hạn | một con số trên tab | bớt hoang mang |

> **Nguyên tắc:** gộp **điều hướng** và **con số**, không gộp **thuật toán** và **dữ liệu**.

---

## 19. Tái điều phối Đọc · Nghe · Hiểu — cái phụ nào thuộc tab nào

### Phát hiện: quãng nhớ đã có, nhưng bị chôn

`memory_item.strength` **đã tính đúng công thức quên**:

```
strength = stage×0.4 + accuracy×0.3 + recency×0.3
recency  = exp(−0.693 × giờ_từ_lần_ôn / half_life)    ← half_life theo stage
```

Nhưng nó chỉ hiện **trong tab Nhớ**. Trong tab Đọc — nơi mắt đang chạm từng từ — con số đó **biến mất**.

> **Sửa không cần thuật toán mới.** Chỉ cần **vẽ** thứ đã có.
>
> ⚠️ **ĐÍNH CHÍNH 2026-12-11 (HUB thẩm định):** đúng **một nửa**. `_exp` bên dưới `strength`
> (`memory_item.dart:116-125`) là **chuỗi Taylor 10 số hạng**, sai **80,3× ở 7 half-life**
> (`0,628` thay vì `0,008`); với `stage=bloom`, từ bỏ **365 ngày** hiện **"vững"** (0,970)
> trong khi đúng là **"đang phai"** (0,670). ⇒ **Sửa hàm mũ TRƯỚC, rồi mới vẽ.**
> Chi tiết + 2 lỗi nữa (ngưỡng tuyệt đối · từ mới hiện ĐỎ): ADR-0102 **D29** ·
> `docs/Bangiao/PROMPT-READ-RECALL-2026-12-11.md` (v3).
>
> ⚠️ **ĐÍNH CHÍNH LẦN HAI (v3) — "chuẩn hoá theo trần" cũng không cứu được.** `stage` chỉ tụt
> khi `markIncorrect()` chạy (`memory_item.dart:180`), `accuracy` chỉ đổi khi có lần ôn ⇒ khi từ
> chỉ trôi thời gian, `0,4×stage + 0,3×accuracy` là **hằng số**, chỉ `recency` (0,3) cử động.
> Đo: `bloom` acc=1 → **3 650 ngày** vẫn `0,7000`, vẫn "vững". Sàn/trần: seed 0,500 · sprout
> 0,559 · … · bloom 0,700 ⇒ **không stage nào đi qua đủ 3 vùng**. Đây là **sai đơn vị đo**,
> không phải sai ngưỡng. Đề xuất: tô theo **`recency`** (đã tự chuẩn hoá theo half-life riêng
> từng stage ⇒ 6/6 stage đủ 3 vùng) — **chờ owner chốt**. ADR-0102 **D29c**.

### Quãng nhớ không phải màu thứ tư

`ColorMode` hiện có `{không màu · loại từ · CEFR · độ khó}`, và code **đã tự chặn xếp chồng**:

> *"A single secondary signal, never recall + difficulty stacks."* — `colored_text_widget.dart:671`

| | Loại từ · CEFR · độ khó | **Quãng nhớ** |
|---|---|---|
| Thuộc về | **từ** | **người học** |
| Bản chất | thuộc tính tĩnh | **trục thời gian** |
| Đổi khi | tra cứu | mỗi lần ôn |

⇒ Quãng nhớ **thay thế** cả ba khi bật. Không xếp chồng. Không phải "màu thứ tư" — mà là **chế độ nhìn khác**.

### Không hiện % trên từng từ

```
vững          ≥ 70%    nền xanh nhạt
đang phai     40–70%   nền vàng nhạt
sắp quên      < 40%    nền đỏ nhạt
```

Mắt đọc chữ, **không đọc số** — nhưng vẫn thấy cái nào đang phai. Số % và thanh 3 chiều hiện **khi chạm**.

> Hiện 100 con số cùng lúc là nhiễu, phá chánh định, và biến việc đọc thành việc đọc số.

### Bảng chuyển chỗ

| Cái phụ | Đang ở | **Nên về** | Vì sao |
|---|---|---|---|
| TTS tạm → file âm | Đọc | **giữ** — nút "nghe đoạn này" | cùng một việc nhìn, khác kênh |
| Dịch · phiên âm · CEFR | Đọc | **giữ** — trong bảng nhỏ khi chạm | thuộc về TỪ |
| **Phân tích ngữ pháp** | Đọc (ẩn) · Hiểu | **Hiểu** | "cấu trúc gì" là câu hỏi xử lý |
| **Tái tạo chữ từ âm** | Nghe | **Đọc** | muốn đối chiếu phải **nhìn thấy chữ** |
| **Quãng nhớ theo từ** | Nhớ (chỉ số) | **Đọc** + **Nhớ** | đọc là lúc tiếp xúc nhiều nhất |

### Nguyên tắc

> **Phụ thuộc ĐẦU RA, không phụ thuộc thói quen cũ.**
> Giúp **đổi trạng thái** thì ở lại; chỉ **tiện tay** thì về đúng cửa.

### Vì sao ngữ pháp "ít người tiếp cận"

Năng lực có, nhưng nằm **sau một nút ẩn** ⇒ **η ≈ 0** dù chất lượng cao. Sửa không phải làm nó to hơn, mà **đưa về đúng cửa** (Hiểu) nơi người dùng đã đang hỏi câu đó.

---

## 20. Ba tab sau tái điều phối — bản mẫu bấm thử

`docs/visual/prototype/tabs/index.html` — dựng lại đúng ba tab hiện có, với hai thay đổi **đề xuất** và một dây nối còn thiếu.

### Đổi ý của lượt này: tạo lời **không** chuyển khỏi Nghe

Ở lượt trước tôi xếp "tái tạo chữ từ âm" vào cột *nên chuyển sang Đọc*. **Sai.** Nó không phải một cái phụ — nó là **bản thể thứ hai của cùng một nội dung**:

```
ContentId.audioFingerprint(file)  →  cùng fingerprint  →  cùng một bản ghi .lrc
```

Và cầu đã có **hai** tiền lệ trong repo, cùng một pattern:

| Cầu | Đưa gì vào Đọc | Dòng |
|---|---|---|
| `CabinReadBridge` | `.lrc` của phiên Cabin | `lib/features/cabin/services/cabin_read_bridge.dart` |
| `YtReadBridge` | phụ đề YouTube + audio | `lib/features/youtube/services/yt_read_bridge.dart` |

Cả hai đều đi đúng bốn bước: `TextProvider.loadTextFile` → `PlayerProvider.loadSong` → `RecentFilesService` → `ShellNavigationRequest.openRead()`. Nghĩa là **phần khó đã xong**; chỉ thiếu một hàm bắc cầu dùng chung cho mọi bản ghi.

> **Một bản ghi, ba cửa** — không chuyển, không nhân đôi.

### Đo lại: che chữ **đã có nút**, không phải "chưa có"

Tôi đã định viết *"enum có mà chưa có nút"*. Đọc kỹ thì sai:

- `KaraokeSettingsSheet.show()` đã có `_LayerVisibilitySegmented` cho **Bản gốc** và **Bản dịch**.
- Ba preset có tên: **Song ngữ** · **Luyện nghe** (mờ) · **Chép chính tả** (ẩn).
- Nút mở nó là `Icons.tune` trong rèm lời — **hai lần chạm**, icon vô danh.

Đây **đúng bệnh của ngữ pháp**: năng lực có, tên có, preset có, nhưng nằm sau một icon không nói gì. Sửa không phải viết thêm — mà **nâng lên một chạm**.

### Gạch chân hay nền? — gạch chân, và **không** đổi nền shell

| | Gạch chân | Nền (shell) |
|---|---|---|
| Code mới | 0 — `WordColorStyle.underline` đã có | phải thêm tầng thứ tư vào `BackgroundDarkness` |
| Tương phản | không đổi nền ⇒ không đo lại | 3 tầng × 5 màu tab × màu phụ, có test riêng |
| Tầng nghĩa | trạng thái của **từ** | không gian của **tab** |
| Rủi ro | không | trộn hai tầng ⇒ lặp lại đúng lỗi "trỗi" |

> **Nền là không gian của tab. Quãng nhớ là trạng thái của từng từ.**
> Cho trạng thái chiếm nền = hai thứ khác tầng nằm cùng tầng.

### Hiểu = 4 câu hỏi + **một người để hỏi**

Code đã tự viết đúng nguyên tắc, trong `understand_ai_context.dart`:

> *"AI là **action**, không phải mode thứ ba."*

Ba hàng rào đã có sẵn: context **chỉ chứa văn bản** (không audio, không lịch sử), cắt theo ngân sách `600 / 1200 / 1600` ký tự, và `_ContextPreviewCard` hiện **nguyên văn** trước khi gửi.

**Còn thiếu:** kết quả câu 4 phải **rơi vào phiên ôn**. Không có thẻ ôn thì hỏi AI là tạo nhiệt — η của Hiểu bằng 0.

### "Tham" làm η tụt — ba dấu hiệu, cả ba đều đang có

| Dấu hiệu | Ở đâu | Nên làm |
|---|---|---|
| 12 nút trên một thanh | `read_top_bar.dart` | không thêm nút; gom về dock |
| Năng lực có, không ai tới | ngữ pháp sau nút ẩn | chuyển cửa → Hiểu |
| Tên có, nút vô danh | che chữ sau `Icons.tune` | nâng lên một chạm |

Ngược lại, **quãng nhớ** là "tham" đúng cách: thuật toán đã có, chỉ chưa vẽ — việc rẻ nhất và đổi trạng thái nhiều nhất.

> **Luật giai đoạn này:** một vòng lặp chỉ nhận **một** thay đổi hình. Muốn thêm cái thứ hai thì bỏ cái thứ nhất. Đó là γ.

### Đính chính 3 — Đọc **cũng có** "che", nhưng che lớp phụ

Owner chỉ ra đúng: tab Đọc đã có nghe + ẩn/hiện. Nhưng phải tách **hai lớp**:

| | Che lớp **phụ** (bản dịch) | Che lớp **chính** (chữ gốc) |
|---|---|---|
| **Đọc** | ✅ `TranslationDisplayMode {hidden·stackedBelow·sideBySide·mixed8020}` + `blurTranslations` (lưu bền) | ❌ không có — **và không nên có** |
| **Nghe** | ✅ | ✅ (tai gánh) |
| **Hiểu** | ✅ pill riêng | ❌ **bị code chặn**: `resolveUnderstandKaraokeStyle()` luôn ép `sourceVisibility = clear` |

> *"Dòng gốc LUÔN hiển thị rõ để các preset ẩn hoặc làm mờ bên Tab Nghe không bao giờ làm trống hay nhoè Tab Hiểu."*
> — `lib/screens/understand_mode/models/sentence_inspector_logic.dart` (Chốt chặn #2)

**Luật:** che **lớp phụ** hợp ở mọi tab (chỉ hoãn phần trợ giúp). Che **lớp chính** chỉ hợp khi có **kênh khác gánh** — ở Nghe là tai; ở Đọc thì không có gì gánh, che chữ = tắt cửa.

### Chỗ đang lệch: chip "Luyện nghe" ở tab Đọc

Nó chỉ làm: `setTranslationDisplayMode(stackedBelow)` + `setBlurTranslations(true)` + `toggleAutoSync()`. **Không có gì liên quan đến nghe.** Tên hứa một việc, nút làm việc khác — λ cao · η thấp ở dạng nhỏ nhất.

> **Sửa:** đổi tên thành **"Tự dịch trước"**; nhường chữ "Luyện nghe" cho nơi thật sự nghe; gộp hai chip trùng (top bar + dock).

### Gộp cụm bản dịch — owner chốt "CÓ"

Tab Đọc có **bốn** chỗ nói về bản dịch; **hai chip đầu là cùng một biến** `blurTranslations` mặc hai cái tên:

| Chỗ | Nhãn | Thao tác |
|---|---|---|
| «Đọc song ngữ» | hiện bản dịch | `stackedBelow` + `blur=false` |
| «Luyện nghe» | **nghe** | `stackedBelow` + `blur=true` + autoSync |
| long-press nút dịch | không nhãn | toggle `blur` |
| sheet «Bố cục đọc» | Ẩn · Dưới · Cột · Trộn | gốc |

**Gộp thành một cụm ba nấc — ánh xạ 1:1:**

| Nấc | Code | Nghĩa |
|---|---|---|
| **rõ** | `stackedBelow` + `blur=false` | đọc song ngữ |
| **mờ** | `stackedBelow` + `blur=true` | tự dịch trước |
| **ẩn** | `hidden` | đọc thuần ngoại ngữ |

Ba tổ hợp của **hai biến đã có** ⇒ gộp **điều khiển**, không gộp engine (D12).

**Không gộp:** `sideBySide` + `mixed8020` = trục **bố cục**, ở lại sheet.

**Bất biến:** (1) chọn `hidden` ⇒ `blurTranslations` tự tắt; (2) chọn **rõ** từ ẩn ⇒ về `stackedBelow`; (3) không thêm enum thứ hai.

### Shell thật: 5 tab — và "3 pha" là nhãn, không phải thanh thứ hai

Đo từ code: `enum _PrimaryTab { home, listen, read, understand, remember }` (`main_shell.dart:134`). Cả `_buildBottomNav()` lẫn `_buildSideRail()` dựng **đúng 5 mục**, màu từ `tab_palette.dart`:

| Tab | Màu | Pha |
|---|---|---|
| Home | `#979797` | *ngoài vòng — gương* |
| Đọc | `#419DE2` | **IN** |
| Nghe | `#A886E1` | **IN** |
| Hiểu | `#C38D17` | **4** |
| Nhớ | `#4BA964` | **UP** |

**Lỗi đã mắc:** bản mẫu `../prototype/index.html` vẽ hàng IN · 4 · UP thành **thanh điều hướng thứ hai** ⇒ mỗi màn hình có hai thanh. Đó là thứ D12 cấm, và lặp lại lỗi D8 với 4 nền.

**Sửa:** 3 pha chỉ hiện ở (1) **nhãn nhỏ** dưới tiêu đề tab đang mở, (2) **màn Home** như gương.

**Bảy cửa cũ = bảy cách gọi năm chỗ:** Xem = `_listenModeIndex == 2` · Viết = `write_studio_screen.dart` (Đọc) · Nói = shadowing (Hiểu). Không cần xây gì mới.

> **Đã chốt (owner): BỎ Home** ⇒ còn 4 tab. Bốn thứ của Home là *công cụ của vỏ máy* ⇒ gom vào **một cửa ⚙**. "Tiếp tục học" về dải **đang dở** ở đầu Đọc/Nghe. Rủi ro còn lại: cửa ⚙ phải dễ thấy.

**Bản mẫu:** `docs/visual/prototype/shell/index.html` — **4 tab** (Đọc · Nghe · Hiểu · Nhớ) + **một cửa ⚙** công cụ. Đề xuất cũ bỏ Home (không áp dụng; Owner giữ Home): bốn thứ của nó (tìm kiếm · model · đăng nhập · cài đặt) là **công cụ của vỏ máy**, không phải một pha. "Tiếp tục học" về dải **đang dở** ở đầu tab Đọc và Nghe.

---

## 21. Chạy bản mẫu — dùng `tool/preview_server.py`, đừng dùng `http.server`

```bash
python3 tool/preview_server.py 8090      # từ gốc repo
```

**Vì sao:** `python3 -m http.server` (SimpleHTTPRequestHandler) **không gửi** `Cache-Control` / `Pragma` / `Expires`. Proxy của môi trường preview thấy vậy thì cache theo URL — sửa HTML xong người xem **vẫn nhận bản cũ** và tưởng "không có thay đổi gì". Đã xảy ra thật ngày 2026-12-11.

`tool/preview_server.py` chống bằng **ba lớp độc lập**:

| Lớp | Làm gì |
|---|---|
| 1 | Mọi response: `Cache-Control: no-store, no-cache, must-revalidate` + `Pragma` + `Expires: 0` |
| 2 | HTML được bơm `?v=<mtime>` vào **mọi link nội bộ** ⇒ URL tài liệu đổi khi file đổi, kể cả khi proxy bỏ qua lớp 1 |
| 3 | Mỗi lần start sinh `BUILD` id, nhúng vào `<meta name="in4up-preview-build">` và phục vụ `/__health` |

**Cách biết mình đang xem bản mới hay cache:** trang gốc `docs/visual/index.html` có **huy hiệu "bản dựng: …"** ở góc phải header.
- Có số (vd `20261211-134211`) ⇒ đang xem bản **mới**, khớp với `/__health`.
- Chữ đỏ *"KHÔNG có (đang xem bản cache cũ)"* ⇒ proxy đang trả bản cũ ⇒ mở `/__health` đối chiếu.


---

## Tổng kết — một công thức, vạn ứng dụng

| Với | g | λ | n | γ |
|---|---|---|---|---|
| **Quốc gia** | Thịnh vượng dài hạn | Giáo dục & tự do học thuật | Lực lượng R&D | Dám đổi mô hình |
| **Cá nhân** | Trưởng thành & thành công | Tần suất học mới | Thời gian đầu tư bản thân | Dũng cảm rời vùng an toàn |
| **Người tu** | Tiến hóa tâm & giải thoát | Chánh niệm & Tuệ căn | Tinh tấn thực chất | Buông xả & vô ngã |
| **In4Up** | Người học tiến bộ thật | Chất tính năng + tri thức nền | Deep work · KnowledgeUnit | Dám xóa · giúp user buông |

**Mokyr:** Tri thức nền tảng là điều kiện bứt phá.
**Aghion-Howitt:** Phá hủy dũng cảm là động cơ tiến hóa.
**Đức Phật:** *"Hãy tự mình thắp đuốc lên mà đi"* — λ cao nhất, n kiên định nhất, γ sâu xa nhất.

> **Không có tăng trưởng thực sự nào — của quốc gia, của cá nhân, của người tu, hay của một app học tập — mà không đi qua cửa của sự buông bỏ.**

---

*Bộ tài liệu trong thư mục này:*

| Tệp | Dùng để |
|---|---|
| `slides/01-title.png` … `15-doc-nghe-hieu.png` | **15 slide 16:9** — xem nhanh, chèn vào Notion/Docs |
| `slides/deck.html` | Slideshow bấm ← → |
| `slides/deck.pdf` | Bản PDF 15 trang để gửi/nhận xét |
| `index.html` | Bản sơ đồ dài, cuộn một mạch |
| `../prototype/index.html` | **Bản mẫu bấm thử** — 3 pha vs 5 tab, có 2 bộ đếm |
| `../prototype/tabs/index.html` | **Bản mẫu 3 tab sau tái điều phối** — Đọc/Nghe/Hiểu, có công tắc quãng nhớ + che chữ |
| `../prototype/shell/index.html` | **Shell 4 tab + cửa ⚙** — màu/thứ tự từ `tab_palette.dart`; đề xuất cũ bỏ Home, không áp dụng |
| `../index.html` | **Trang gốc bộ tài liệu** — một cửa vào cho cả bản mẫu + slide |
| `../plan/index.html` | **Từ vựng mặt bằng** — phòng · cửa · đường · phụ nền (D20, §15c); mặt bằng SVG + máy phân loại 6 nhánh + 13 thẻ tự kiểm |
| `../mirror/index.html` | **Gương đi đâu khi Home mất** — chín khối → bốn tầng (D21, §15d); so sánh Home cũ vs Nhớ mới, khối gương gấp/bung |
| `../planning/index.html` | **Quy hoạch phát triển** — quét toàn repo, nút thắt là cửa ra (D22); phương châm + 5 luật + 3 chặng. Nguồn: `docs/strategy/QUY-HOACH.md` |
| `../use/index.html` | **"Dùng" không phải tab thứ năm** — ẩn dụ bếp (mua·nấu·trữ·ăn) đối chiếu code; Nhớ = 3 tầng; cảnh báo Thư viện chung mất cửa khi bỏ Home (D23) |
| `README.md` | Bản chữ này — đọc trong editor, không cần trình duyệt |
