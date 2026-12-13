# Bộ não phát triển In4Up — công thức g = η × λ × n × ln(γ)

> **Trạng thái HUB: BẢN ĐỀ XUẤT để thảo luận, chưa được Owner phê duyệt.** Nguồn: PR #357 · READ-RECALL-001, head `adfc01d8`. Việc nhập tài liệu không phải chấp nhận ADR, công thức, số liệu, thay đổi tab hay lộ trình; các câu mang giọng quyết định ở dưới chỉ là đề xuất của tác giả. Không triển khai theo tài liệu này nếu chưa có thư/quyết định riêng. Các số liệu repo là ảnh chụp cũ, không phải số hiện tại; % và điểm số là giả định, không phải đo hành vi hay kết quả học tập.
>
> **Lưu ý phép đo NFC:** số 14 thường + 14 hoa = 28 chỉ là kết quả **mô phỏng Python**, không phải phép đo Dart thật; 16 cặp cùng ccc là câu hỏi về chính sách so khớp, không phải lỗi NFC. Cần test Dart trực tiếp và QA trước khi kết luận về app. A/B/C chưa chọn. Xem `docs/Bangiao/DINH-CHINH-READ-RECALL-001.md`; THƯ-11 đã cấp để sửa phép mũ, THƯ-12 kiểm GPL chưa cấp.
>
> Tài liệu/slide trực quan đã nhập chọn lọc làm tư liệu lịch sử từ #357 `dd8657c1`; **chưa được duyệt**. ADR-0102 chưa được HUB nhập hoặc cấp: cần xử lý trùng số trước. Các slide/PDF tách riêng không tự mang cảnh báo này.
> **Phạm vi:** triết lý + cách đo + cách đặt tên điều hướng. **Không phải** đặc tả tính năng.
>
> ### ⚠️ Đây là **mô hình thiết kế / ẩn dụ**, KHÔNG phải kết quả thực nghiệm (HUB bắt ở `1553714a`)
>
> `g = η·λ·n·ln(γ)` là **cách nói một ý tưởng bằng ký hiệu** — để quyết định thiết kế cho nhất
> quán. Cách áp dụng và biến `η` cho việc học ở In4Up **chưa** được kiểm bằng thực nghiệm,
> và **không** dùng để dự đoán. Ba giới hạn phải nói rõ:
>
> | Chỗ | Sự thật |
> |---|---|
> | `ln(γ)` | **không xác định** khi `γ ≤ 0` · **âm** khi `0 < γ < 1` ⇒ công thức chỉ có nghĩa khi `γ > 1`. Bảng *"nếu = 0"* dưới **không phải** toán học — đó là **ẩn dụ về hệ quả thiết kế**, đừng đọc như kết quả |
> | `η = giờ tương tác / giờ mở` | **proxy hoạt động**, không đo trực tiếp *"thời gian hiểu"*. Đo được **hành vi**, không đo được **hiểu** |
> | đổi `KnowledgeUnit` / interval | **không tự chứng minh** là đã học được. Đổi cấu trúc dữ liệu ≠ người học giỏi lên |
>
> **Các % theo mode trong tài liệu này là ƯỚC LƯỢNG.** Kết luận *"đầu tư Nhớ/Viết tốt hơn Xem"* là
> **giả thuyết cần đo**, không phải kết luận từ dữ liệu. Muốn biến thành kết luận thì phải có phép
> đo trước/sau trên người học thật.
> **Bản trực quan:** `docs/visual/nobel-g/` — 12 slide · `index.html` · `README.md`
> **Câu hỏi duy nhất của mọi quyết định:** *"Cái này đổi trạng thái hiểu biết, hay chỉ tạo nhiệt?"*

---

## 1. Công thức

```
g = η × λ × n × ln(γ)
```

| Biến | Nghĩa | Dhamma | Ở đâu trong In4Up | Nếu = 0 |
|---|---|---|---|---|
| **λ** | chất lượng / xác suất tạo hiểu biết mới | Tuệ căn | tri thức nền, chất tính năng | app đẹp mà rỗng |
| **n** | lượng nỗ lực thật | Tinh tấn | giờ deep work, KnowledgeUnit | người học đứng yên |
| **γ** | độ lớn bước nhảy | Buông xả | dám xóa, giúp user buông thói quen | đi mãi một vòng |
| **η** | hiệu suất chuyển hóa | (hao phí) | `1 − điện trở` | nỗ lực thành nhiệt |
| **g** | người học tiến bộ thật | Giải thoát | recall đúng · interval đổi | — |

Là **phép nhân**: nếu một thừa số bằng 0 thì g bằng 0. Riêng γ phải dương để ln(γ) xác định; khi γ = 1 thì ln(γ) = 0. Đây là ẩn dụ thiết kế, không phải phép đo năng lực học.

### Vì sao phải thêm η

Công thức gốc ngầm giả định **mọi nỗ lực đều thành bàn thắng**. Thực tế thì không:

```
Ví dụ giả định: 30 phút mở app  →  12 phút tương tác   →   η proxy = 40% (không đo trực tiếp mức hiểu)
```

Điện trở ăn vào `n` **trước khi** `n` kịp thành bàn thắng. Bỏ η đi thì mọi báo cáo "người dùng học 30 phút/ngày" đều là số đẹp nhưng vô nghĩa.

---

## 2. Ba tầng: gôn · đường đi · điện trở

> *"Nguyên lý như là bóng vào gôn. Kỹ thuật: dùng chân, mình, đầu, lừa, chuyền, nhiều người — cũng chỉ để phục vụ 1 mục đích là ghi bàn."* — owner

| Tầng | Trong bóng đá | Trong In4Up | Tính chất |
|---|---|---|---|
| **GÔN** | bóng vào lưới | **học phải đổi trạng thái hiểu biết** | bất biến |
| **ĐƯỜNG ĐI** | chân · đầu · lừa · chuyền | 7 mode · 31 module · AI · UI | khả biến |
| **ĐIỆN TRỞ** | chạy nhiều, chuyền đẹp, 0 hướng gôn | 9 lựa chọn trước khi học · streak ảo · 117 thẻ in-flight | hao phí |
| **HLV** | người đặt gôn | `AGENTS.md` — luật khóa, cách mở | thể chế |

**Ronaldo ≠ Messi, cùng một gôn.** Sút xa / không chiến / thể lực ↔ rê bóng / chuyền khe / nhịp độ. Hai bộ kỹ thuật trái ngược, cùng một điểm đến.

> Ngôi sao không phải người có **nhiều kỹ thuật nhất** — mà là người kỹ thuật nào cũng **quy về gôn**.

**Nghịch lý đội bóng:** 11 người hiểu gôn thắng 1 ngôi sao + 10 người đi dạo giữa sân.

### Điện trở không phải "người dở"

Điện trở trong mạch **không phải linh kiện hỏng** — nó là linh kiện đúng đặt sai chỗ. Trong In4Up:

- người giỏi bị đặt sai vị trí
- kỹ thuật đúng bị dùng sai lúc
- một bước quy trình mắc vào dòng chảy

Đối xử với điện trở như "người dở" sẽ dẫn tới đổ lỗi. Đối xử như **hao phí đo được** sẽ dẫn tới sửa mạch.

---

## 3. IN → 4 → UP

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

### Đối chiếu với "đầu vào – xử lý – đầu ra"

Bạn nói đúng, nhưng nó **chặt hơn** IPO thông thường ở hai điểm:

| | IPO thông thường | Văn–Tư–Tu |
|---|---|---|
| Đầu ra | sản phẩm/biến đổi dữ liệu | **trạng thái hiểu biết của chính người học** |
| Vòng lặp | tuyến tính | **xoáy ốc** — Tu xong lại Văn ở tầng cao hơn |
| Thước đo | có/không có output | **có đổi trạng thái hay không** (đây là gôn) |
| Nếu thiếu | vẫn có thể có output rỗng | **không có bàn thắng** |

Nói cách khác: IPO mô tả **dòng chảy**. Văn–Tư–Tu mô tả **dòng chảy + điều kiện thành công**. Đó là lý do `g` cần `γ` và `η` chứ không chỉ cần đầu ra tồn tại.

### Bốn câu hỏi của pha "4"

Thiếu một câu là mắt đã đọc mà chưa có gì đi vào:

1. **Là gì?** → nhận dạng (âm, chữ, hình)
2. **Nghĩa gì?** → hiểu
3. **Dùng sao?** → ứng dụng, ví dụ, ngữ cảnh
4. **Nhớ bằng gì?** → neo (hình ảnh, câu chuyện, vị trí, âm thanh)

Pha "4" là nơi **dễ tạo nhiệt nhất** vì ba câu đầu có thể trả lời bằng cách xem — chỉ câu 4 mới buộc phải làm.

---

## 4. Đo η

### Ba bộ đếm

| # | Bộ đếm | Nguồn |
|---|---|---|
| 1 | Giờ mở app | tổng thời gian phiên |
| 2 | Giờ có tương tác | có chạm / trả lời / sửa |
| 3 | Số lần trạng thái đổi | KnowledgeUnit · interval SRS · điểm âm vị |

```
η = (2) ÷ (1)
```

`(3)` là **bằng chứng không cãi được**. Nếu `(3) = 0`, mode đó đang tạo nhiệt dù `(1)` rất đẹp.

### η ước lượng theo mode

> Con số dưới đây là **ước lượng để ưu tiên**, không phải số liệu công bố. Phải đo thật trước khi dùng trong báo cáo.

| Mode | η | Vì sao |
|---|---|---|
| Nhớ | ~78% | recall sai là biết ngay |
| Viết | ~65% | sản phẩm kiểm được |
| Nói | ~60% | điểm âm vị đổi |
| Đọc | ~55% | KnowledgeUnit tăng |
| Nghe | ~50% | mốc câu giữ được |
| Hiểu | ~45% | khó kiểm — cần đo |
| **Xem** | **~32%** | **dễ thành nhiệt nhất** |

### Cách đọc g theo mode

```
g = Σ ( η_mode × n_mode ) × λ × ln(γ)
```

Trong ngoặc là **phép cộng**, ngoài ngoặc là **phép nhân**. Vì vậy:

- Không thể lấy trung bình η giữa các mode.
- Gộp 7 mode thành "tổng thời gian học" là **san phẳng η** — và san phẳng η là tự lừa mình.
- Đầu tư vào Nhớ và Viết có lợi hơn đầu tư vào Xem, tính trên mỗi giờ người dùng bỏ ra.

---

## 5. Năm điện trở đang mắc trong mạch In4Up

| # | Điện trở | Vì sao hao phí | Sửa được? |
|---|---|---|---|
| R1 | 9 lựa chọn trước khi bắt đầu nghe | mỗi bước chọn là một lần mất đà | được — giảm còn ≤2 |
| R2 | Streak và huy hiệu khoe hoạt động | thưởng cho việc mở app | được — đổi sang thưởng đổi trạng thái |
| R3 | 117 thẻ in-flight | mỗi thẻ là một lần đổi ngữ cảnh | được — cắt xuống ~20 lõi |
| R4 | Chờ khởi động AI / nạp model | người học rời đi trong 3 giây | được — warm-up + loading có nghĩa |
| R5 | Báo "đã học" mà không đổi trạng thái | số đẹp lên, tuệ không lên | **khó nhất** — đụng logic đếm |

### Đòn bẩy rẻ nhất

| Sửa một bước chọn | Thêm một tính năng |
|---|---|
| tăng g cho **mọi** người dùng | tăng g cho **một nhóm nhỏ** |
| **mọi ngày**, mãi mãi | có thể, hoặc không ai dùng |
| không cần tính năng mới | cần code + test + i18n + QA |

> Tăng `n` 10% rất khó. Giảm điện trở 30% thì dễ — mà η nhân thẳng vào g.

---

## 6. Điều hướng: 3 pha, không phải 7 cửa

### Vấn đề

7 lựa chọn ngang hàng = 7 lần phân vân. Hình nhanh hơn chữ khi nhận ra **một** biểu tượng quen; nhưng khi phải **chọn** giữa 7 hình trừu tượng, hình va vào nhau.

### Ba phương án đã cân nhắc

| | A — giữ 5 tab chữ | B — 3 pha **chữ + icon** | C — 7 biểu tượng thuần |
|---|---|---|---|
| Số cửa | 5 | **3** | 7 |
| Dạy được Văn–Tư–Tu | ✕ | ✓ | ✕ |
| Người mới đoán được | ✓ | ✓ | ✕ |
| Quét nhanh khi đã quen | vừa | ✓ | nhanh nhất |
| Rủi ro | 5 lần phân vân | 1 lần làm quen | 7 hình lẫn nhau |

**Chọn B.** Lý do: khi số cửa giảm từ 7 xuống 3, **cả chữ và hình đều thắng**. Đây là γ áp vào UI — bỏ bớt để cả hai cùng chạy được.

Mắt · tai · não · biểu tượng nhớ **không bị bỏ** — chúng thành icon **bên trong** từng pha, nơi chỉ có 2–3 lựa chọn.

### Ánh xạ (không đổi hành vi)

| Tab hiện tại | Thuộc pha | Ghi chú |
|---|---|---|
| Đọc | IN — Văn | giữ nguyên |
| Nghe | IN — Văn | giữ nguyên |
| Hiểu | 4 — Tư | nơi bốn câu hỏi diễn ra |
| Nhớ | UP — Tu | bằng chứng cứng |
| **Home** | **gương soi g** | **không phải một pha — đứng ngoài vòng** |

> **Ràng buộc:** gộp **điều hướng** ≠ gộp **điểm**. Ba skill SM-2 Hiểu–Nghe–Đọc vẫn **tách riêng tuyệt đối** theo `AGENTS.md`. Đọc lại: điều hướng là đường đi; điểm là gôn.

### Chưa làm

Đổi `main_shell.dart` cần ADR riêng + ảnh trước/sau + QA máy thật + 8 locale. Tài liệu này chỉ chốt hướng.

---

## 7. Dashboard đề xuất: gương soi g

```
┌─────────────────────────────────┐
│  Chào bạn            [g hôm nay]│
│  Tiếp tục học — dữ liệu thật     │
│ ┌─────────────────────────────┐ │
│ │  g của bạn              7.2 │ │
│ │  λ Chất lượng tỉnh thức 7/10│ │
│ │  ███████░░░                 │ │
│ │  n Tinh tấn thực chất   8/10│ │
│ │  ████████░░                 │ │
│ │  γ Buông bỏ hôm nay     4/10│ │
│ │  ████░░░░░░                 │ │
│ │  η Hiệu suất chuyển hóa  40%│ │
│ │  ██████░░░░                 │ │
│ │ → n tốt, λ thấp, η thấp:    │ │
│ │   bạn đang mở app nhiều     │ │
│ │   nhưng học ít. Thử nghe    │ │
│ │   liền, không chọn gì.      │ │
│ └─────────────────────────────┘ │
│ ┌─────────────────────────────┐ │
│ │ ▶ Tiếp tục: Nghe 0.3× · 12p │ │
│ └─────────────────────────────┘ │
│  [ĐỌC] [NGHE]  [HIỂU] [NHỚ]     │
│        ••• Thêm                 │
└─────────────────────────────────┘
```

Bốn nguyên tắc:
1. **1 CTA chính** — phần còn lại vào `•••` (đây là γ trong UI)
2. **Không khoe n ảo** — không khoe streak lướt; khoe trạng thái đổi
3. **7 mode = 1 vòng** — không 7 tab rời rạc
4. **Zombie Detector** — app: feature 30 ngày không dùng sâu → phá sản; user: đúng giờ mà tâm không tiến → tăng λ

---

## 8. Zombie Detector

### Ba bẫy quốc gia → ba bẫy app

| Bẫy | Ở quốc gia | Ở In4Up |
|---|---|---|
| Cứu zombie | bơm tiền giữ công ty cũ | giữ tính năng cũ vì "đã làm rồi" |
| Độc quyền | tập đoàn lớn chặn startup | một feature lớn nuốt hết tài nguyên |
| Bảo hộ quá mức | sợ cạnh tranh, dựng tường | sợ mở ra ngoài, chất lượng đổi mới giảm |

### Checklist zombie tâm linh (người học)

- [ ] Ngồi đúng giờ nhưng tâm không tiến
- [ ] Thuộc lý nhưng phiền não không giảm
- [ ] Bám vào "pháp môn / tính năng của tôi đúng nhất"
- [ ] Sợ tiếp xúc cái mới
- [ ] **n cao nhưng λ = 0**

Giải pháp: **không thêm n. Tăng λ, dũng cảm γ.**

---

## 9. Lộ trình gieo trồng

| Giai đoạn | Biến | Việc | Quả ngọt |
|---|---|---|---|
| 1 · Xây nền | tăng n | code quality, CI xanh, Knowledge schema | nền vững |
| 2 · Khai mở | tăng λ | guided path, Attention Score, mở Great Library | hiểu sâu bắt đầu |
| 3 · Nhảy vọt | tăng γ | dám xóa, giúp user buông thói quen | ln(γ) lớn, g bùng nổ |
| **xuyên suốt** | **giảm điện trở** | **dẹp R1–R5** | **η tăng ngay, rẻ nhất** |

Bước đi đầu tiên rẻ nhất: **dẹp R1 và R4** — hai điện trở này sửa nhanh nhất và tác động tức thì, không cần tính năng mới.

---

## 10. 8 chánh đạo → 3 khâu + 4 nền

> *"8 chánh đạo được gom thành 3: đầu vào chánh kiến, xử lý tư, đầu ra ngữ và nghiệp. Còn tấn, niệm, định là support cho 3 khâu trước."* — owner

Cách gom này trùng khớp **tam học** (tisikkhā) trong kinh điển — tuệ · giới · định — và chỉ thiếu **một chi**: chánh mạng. Đó không phải chỗ cần sửa công thức, mà là chỗ cần **nhận ra một lớp thứ tư**: nền.

### Ba khâu — xứng đáng có cửa

| Khâu | Chi | Cửa | Vòi (mode) | Ghi chú |
|---|---|---|---|---|
| **VÀO** | Chánh kiến | mắt + tai | Đọc · Xem · Nghe | 3 vòi, 2 cửa |
| **XỬ LÝ** | Chánh tư duy | ý | Hiểu — bốn câu hỏi | 1 vòi, 1 cửa |
| **RA** | Chánh ngữ · Chánh nghiệp | khẩu + thân + ý | Nói · Viết · Nhớ | 3 vòi, 2 cửa |

### Bốn nền — không làm cửa

| Chi | Là gì | Ở In4Up | Vì sao không làm tab |
|---|---|---|---|
| **Chánh mạng** | môi trường sống đúng, không nuôi mình bằng hại người | thư viện, cộng đồng, **không nghiện hoá** | nghiện hoá là chi này bị bán đi để lấy số |
| **Chánh tấn** | nhịp bền, không bỏ giữa | nhịp học, **không streak ảo** | streak là tấn giả — chạy vì lửa, không vì đường |
| **Chánh niệm** | biết mình đang làm gì | Attention Score | đây là **chất lượng ánh sáng**, không phải căn phòng |
| **Chánh định** | một việc một lúc | tập trung, không 7 tab | định là điều kiện của cả ba khâu, không phải một khâu |

> Hệ quả: nếu dựng cửa cho bốn nền, người học sẽ **đứng ở cửa thay vì bước đi** — và nav bắt đầu trỗi ngay từ đó.

### Cấp bậc: cửa vào → mode → nguồn

```
tầng 1   CỬA VÀO     mắt · tai · ý          ← nav
tầng 2   MODE        Đọc · Xem · Nghe ...    ← trong cửa
tầng 3   NGUỒN       PDF · Web · Ảnh · Video ← không bao giờ là nav
```

Nguồn là tầng 3 vì đổi nguồn **không đổi cửa, không đổi đầu ra**. Đây cũng chính là câu trả lời cho câu hỏi "trước đây đã đọc mà còn xem": chúng không phải hai cửa, chúng là **hai vòi của cùng một cửa**.

---

## 11. Giải nỗi băng khoăng "đã đọc mà còn xem"

### Chẩn đoán

Trỗi **không** xảy ra vì có nhiều lựa chọn. Nó xảy ra vì **hai thứ khác bản chất bị đặt cùng một tầng**.

| Mode | Cửa | Đầu ra | Kết luận |
|---|---|---|---|
| Đọc | mắt | hiểu + KnowledgeUnit | cùng cửa, cùng đầu ra → **anh em ruột** |
| Xem | mắt | hiểu | cùng cửa, cùng đầu ra → **đứng cạnh không trỗi** |
| Đọc vs Nhớ | mắt vs ý | hiểu vs recall | khác cửa, khác đầu ra → **phải khác tầng** |

### Ba quy tắc

1. **Một mode = một đầu ra, không phải một đầu vào.** Đọc và Xem cùng cửa (mắt), cùng đầu ra (hiểu) ⇒ chúng là anh em ruột, đứng cạnh nhau không trỗi.
2. **Cùng cấp chỉ khi cùng bản chất.** Khác bản chất thì phải khác tầng. Cửa vào · việc xử lý · dấu vết đầu ra là ba tầng, không phải ba nút ngang hàng.
3. **Cái gì hỗ trợ thì không làm tab.** Tấn · Niệm · Định là **lớp nền**, không phải đích đến. Biến chúng thành tab chính là lúc nav bắt đầu trỗi.

### Vì sao điều này tối ưu theo triết lý

| | Cách cũ | 3 pha + nền |
|---|---|---|
| Câu hỏi khi mở app | "học cái nào?" | "hôm nay có nguồn nào?" |
| Số lựa chọn cùng lúc | 5 tab + 9 chip | 3 pha + 2–3 mode |
| Trỗi | có (khác bản chất cùng tầng) | không (cùng bản chất mới cùng tầng) |
| Nền | thành tab ⇒ đứng ở cửa | thành ánh sáng ⇒ bước đi |
| η | thấp vì phân vân | cao vì một việc một lúc |

> Đây chính là **chánh định áp vào UI**: một việc một lúc, và lớp nền không được đòi hỏi sự chú ý.

### Bản mẫu bấm thử

```
docs/visual/prototype/index.html
```

Chạy: `python3 -m http.server 8090 --bind 0.0.0.0 --directory docs/visual/prototype`

Bản mẫu này chỉ chứng minh **hình học điều hướng**, có hai bộ đếm:
- **Số lựa chọn cùng lúc** — chỗ "trỗi" sinh ra
- **Số lần chạm để bắt đầu** — hao phí thật

> ⚠️ Con số trong bản mẫu là của **bản mẫu**, không phải số đo của app hiện tại. Muốn có số thật thì phải chạy `NOBEL-ETA-001`.

---

## 12. Quạt gấp — bốn nền ẩn hiện linh hoạt

> *"Chúng là support cho 3 cái vào xử lý ra, nên như cái quạt gấp gọn khi không cần nhưng bung khi cần và nằm nơi tiện lợi để ẩn hiện linh hoạt."* — owner

Đây là **phương trâm dự án** áp vào UI, và nó khớp chính xác với chánh định: *gấp lại chính là định*.

### Hình dạng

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
| **Mặc định gấp** | bung sẵn là biến nó thành cửa thứ tư — đúng thứ D8 cấm |
| **Không badge, không số đỏ** | badge là cách biến nền thành cửa mà vẫn nói "tôi không phải cửa" |
| **Trạng thái nhớ, không tự bung** | tự bung = giành chú ý = phá chánh định |

### Chỗ đặt

Ngay dưới CTA chính, **trên** danh sách nội dung — nơi tay đã ở đó khi cần tra, nhưng mắt không bị kéo khi không cần.

**Bản mẫu:** `docs/visual/prototype/index.html` — khối "lớp nền" bấm được, bộ đếm *lựa chọn cùng lúc* thay đổi khi bung/gấp (1 → 4).

---

## 13. Chánh mạng như một cam kết kiểm được

> Owner: *"Có, nên đảm bảo an toàn dữ liệu người dùng."*

Cam kết không cổng là cam kết rỗng. Đề nghị bốn điều **kiểm được bằng máy**:

| # | Cam kết | Cách kiểm |
|---|---|---|
| 1 | **Không infinite scroll** | mọi danh sách có điểm dừng nhìn thấy được (hết trang / hết hôm nay) — cổng CI đọc danh sách widget cuộn vô hạn |
| 2 | **Không streak phạt** | bỏ một ngày không mất gì; streak chỉ đếm, không đe |
| 3 | **Không thông báo gây lo** | nhắc học phải kèm nội dung, không chỉ "bạn đang mất chuỗi" |
| 4 | **Đo được** | vi phạm phải có test bắt, không dựa vào lời hứa |

### An toàn dữ liệu — chia thành bốn tầng kiểm được

"An toàn dữ liệu" dễ thành lời hứa chung. Tách ra:

| Tầng | Nghĩa | Kiểm bằng |
|---|---|---|
| **Mất máy** | dữ liệu không mất | export / import thử định kỳ trên máy thật |
| **Mất app** | xoá app không mất dữ liệu | reinstall test + đường sync |
| **Mất mạng** | offline vẫn đủ chức năng | chạy máy bay một tuần |
| **Mất niềm tin** | không gửi gì lên cloud khi chưa cho phép | BYOK + nhật ký mạng hiển thị được |

In4Up đã **offline-first** và **BYOK** — nền đúng. Nhưng "an toàn" chỉ thành thật khi **export/import được chạy thử định kỳ**, và người dùng **nhìn thấy được cái gì đã rời máy**.

> 🚨 **Rủi ro lớn nhất không phải hack — mà là mất máy.** Người dùng mất điện thoại là mất toàn bộ KnowledgeUnit, lịch sử ôn, interval SRS. Offline-first bảo vệ dữ liệu khỏi cloud, nhưng không bảo vệ khỏi mất thiết bị. Đây là điện trở lớn nhất còn chưa được đo.

---

## 14. Gộp tool của Nhớ — cần, nhưng không phải gộp engine

Đo thật trong repo:

| Engine | Phạm vi | Thuật toán | Quy mô | Nav |
|---|---|---|---|---|
| `lib/screens/memory_mode/` | NHỚ · từ vựng | **SM-2** | 9.541 dòng · 34 file | tab NHỚ |
| `lib/features/learn_by_heart/` | NHỚ · bài kinh | **FSRS** | 10.751 dòng · 37 file | hub riêng |
| `lib/knowledge/` | lớp dưới | ReviewEvent | 6.868 dòng · 36 file | không có UI |

Cộng lại **27.160 dòng** — và **ba đồng hồ khác nhau**.

### Vấn đề không phải ba bộ máy — mà là ba đồng hồ

Cùng một người dùng có **3 con số "đến hạn" khác nhau ở 3 nơi**. Đây là trỗi ở **tầng dữ liệu** — nguy hiểm hơn trỗi ở tầng nav, vì người dùng **không nhìn thấy để tránh**.

### Ba việc nên làm, theo thứ tự

**1 · GIỮ — không gộp engine.**
SM-2 cho từ vựng và FSRS cho bài kinh **khác bản chất**: một cái tối ưu độ bền ký ức, một cái tối ưu tái hiện nguyên văn. Gộp là làm mất đặc tính — và vi phạm quy tắc vàng "3 skill SM-2 tách riêng".

**2 · MỘT CỬA — hợp nhất điều hướng, không hợp nhất thuật toán.**
Dưới pha UP chỉ còn **một** chỗ vào ôn tập, bên trong chia hai thẻ: *Từ vựng (SM-2)* và *Bài kinh (FSRS)*. Một cửa, hai đồng hồ **dán nhãn rõ** — không phải hai cửa cùng tên Nhớ.

**3 · MỘT ĐỒNG HỒ — chọn một con số.**
Chọn **một** con số "đến hạn hôm nay" hiển thị trên tab. Các con số khác chỉ hiện **bên trong** pha UP, có nhãn engine.

### Tính năng cụ thể đề nghị gộp / giảm

| Hiện tại | Đề nghị | Lợi |
|---|---|---|
| 3 chế độ xem (Vườn · Danh sách · Flashcard) | giữ, nhưng **không để người dùng chọn làm bước đầu** — mặc định một chế độ, đổi ở Cài đặt | giảm 1 quyết định |
| 5 hành động trong menu mỗi bài | giữ đủ, nhưng **"Ôn" là mặc định** khi chạm vào bài; 4 cái còn lại vào menu | giảm 1 bước |
| 16 icon ở thanh trên màn Nhớ | gom còn **4**: ôn · thêm · sắp xếp · cài đặt | giảm 12 mục |
| 3 con số đến hạn khác nhau | một con số trên tab, chi tiết trong pha UP | bớt một nguồn hoang mang |

> **Nguyên tắc:** gộp **điều hướng** và **con số**, không gộp **thuật toán** và **dữ liệu**.

---

## 15. Tái điều phối Đọc · Nghe · Hiểu — cái phụ nào thuộc tab nào

### Đo được trong repo (2026-12-11)

| Tab | Đang có | Cái phụ |
|---|---|---|
| **Đọc** | đọc chữ, `ColorMode {loại từ · CEFR · độ khó}`, `WordEntry` có `phonetic`/`partOfSpeech`/`userDifficulty`, 3 chiều `SkillReviewData` (SM-2 riêng: hiểu/nghe/đọc) | TTS tạm → file âm · dịch · phiên âm · CEFR · ngữ pháp (ẩn) |
| **Nghe** | nghe audio | tái tạo chữ từ âm |
| **Hiểu** | phân tích ngữ pháp | tổng hợp chữ + nghe + AI |

### Phát hiện 1 — quãng nhớ đã có, nhưng bị chôn

`memory_item.strength` **đã tính đúng công thức quên**:

```
strength = stage×0.4 + accuracy×0.3 + recency×0.3
recency  = exp(−0.693 × giờ_từ_lần_ôn / half_life)     ← half-life theo stage
```

Nhưng nó chỉ hiện **trong tab Nhớ**. Trong tab Đọc — nơi mắt đang chạm từng từ — con số đó **biến mất**. Đây chính là điều owner gọi là *"chưa thể hiện quãng nhớ sống động"*.

**Sửa không cần thuật toán mới.** Chỉ cần **vẽ** thứ đã có.

> ### ⚠️ ĐÍNH CHÍNH 2026-12-11 — "chỉ cần vẽ" là **đúng một nửa**
>
> HUB thẩm định prompt thi hành và bắt được lỗi ở **hàm mũ bên dưới** `strength`:
> `_exp` (`lib/screens/memory_mode/models/memory_item.dart:116-125`) là **chuỗi Taylor 10 số hạng**,
> không phải `exp`. Nó chỉ trả 0 khi `x < -10`, nên vùng `[-10, −4]` **không ai chặn** và chuỗi
> cộng dồn thành giá trị **lớn dần** rồi bị `clamp` về 1,0.
>
> | Số half-life trôi | `exp` đúng | `_exp` | Sai |
> |---|---|---|---|
> | 5 | 0,031273 | 0,048008 | 1,5× |
> | 6 | 0,015639 | 0,134490 | 8,6× |
> | **7** | **0,007821** | **0,628068** | **80,3×** |
> | 10 | 0,000978 | 1,000000 | 1 022× |
>
> **Hệ quả:** càng quên lâu, tín hiệu càng báo **"nhớ tốt"** — đúng chiều ngược. Với
> `stage = bloom` (half-life 720 h = 30 ngày): từ bỏ **365 ngày** hiện `0,970` (**"vững"**)
> trong khi số đúng là `0,670` (**"đang phai"**).
>
> **Nên câu trên phải đọc là: *thuật toán khung đã có — nhưng một mắt của nó đang hỏng*.
> Vẽ trước khi sửa = vẽ tín hiệu nhớ sai cho người học.**
>
> Cùng đợt kiểm tra còn hai lỗi nữa: **(a)** ngưỡng tuyệt đối `0,70` khiến **2/6 stage
> không bao giờ lên xanh** (trần `seed` = 0,60 · `sprout` = 0,68) ⇒ phải chuẩn hoá theo
> `recallCeiling = progressRatio×0.4 + 0.6`; **(b)** `totalReviews == 0` trả `0.0` ⇒
> **từ mới hiện ĐỎ y như từ đã quên**. Chi tiết + cách sửa:
> `docs/Bangiao/PROMPT-READ-RECALL-2026-12-11.md` (v3) · ADR-0102 **D29**.
>
> ### ⚠️ ĐÍNH CHÍNH LẦN HAI — "chuẩn hoá theo trần" cũng **không cứu được** (v3)
>
> Vòng thẩm định thứ hai bắt được điều quan trọng hơn cả ba lỗi đầu: **thang đo không đi qua
> được ba vùng ở bất kỳ stage nào.**
>
> Lý do nằm ở chỗ ít ai để ý: `stage` **chỉ tụt khi `markIncorrect()` chạy**
> (`memory_item.dart:180`) — **không có** cơ chế hạ stage theo thời gian. `accuracy` cũng chỉ
> đổi khi có lần ôn mới. Nghĩa là khi một từ chỉ **trôi theo thời gian**,
> **`0,4×stage + 0,3×accuracy` là hằng số** — chỉ `recency` (trọng số **0,3**) cử động.
>
> | stage | sàn (recency→0) | trần | sàn/trần | Kết cục |
> |---|---|---|---|---|
> | seed | 0,30 | 0,60 | 0,500 | kẹt "đang phai" |
> | sprout | 0,38 | 0,68 | 0,559 | kẹt "đang phai" |
> | tree | 0,46 | 0,76 | 0,605 | kẹt "đang phai" |
> | branch | 0,54 | 0,84 | 0,643 | kẹt "đang phai" |
> | bud | 0,62 | 0,92 | 0,674 | kẹt "đang phai" |
> | bloom | 0,70 | 1,00 | **0,700** | **kẹt "vững"** |
>
> `bloom`, `accuracy = 1`: 365 ngày ra `0,7001`; **3 650 ngày** — mười năm — vẫn `0,7000`,
> vẫn **"vững"**. Chia theo trần không cứu gì, vì trần của `bloom` = 1,0.
>
> **Đây là sai đơn vị đo, không phải sai ngưỡng.** `strength` trộn ba thứ khác đơn vị
> (giai đoạn · độ chính xác · độ mới) thành một số; hai số hạng đầu **đứng yên** khi thời gian
> trôi, nên tổng không thể đi qua ba vùng.
>
> ### 🔎 VIỆC SỬA HÀM MŨ ĐÃ ĐƯỢC CẤP — `VOCAB-EXP-001`
>
> HUB đã cấp **THƯ-11 / `VOCAB-EXP-001`** (commit `1756b63`, `📋 proposed`, chưa có người nhận).
> Thẩm định trên đúng cây HUB: **kiểm thư đạt**, cổng mã **0 ĐỎ**, README lệch đúng như HUB khai;
> QA máy thật **chưa kiểm** (HUB ghi trung thực). Mã `READ-RECALL-EXP-001` tôi từng đề xuất
> **là mã chết** — mã thật là `VOCAB-EXP-001`.
>
> ### ✅ OWNER ĐÃ DUYỆT: tô gạch chân theo **`recency`** (phương án ①)
>
> `recency = exp(−0,693 × giờ kể từ lần ôn / halfLife của stage)`. Đo **6/6 stage** đều đi qua đủ
> ba vùng (0 nhịp = vững · 1 nhịp = đang phai · 2 nhịp = sắp quên). **Không** đổi `0,4/0,3/0,3`,
> **không** đổi tab Nhớ, **không** cần ADR mới.
>
> **Đánh đổi tác giả đề xuất, chưa được Owner chốt:** `recency` không tính `accuracy` ⇒ từ ôn sai nhiều lần nhưng vừa ôn
> vẫn "vững". `accuracy` **vẫn còn nguyên** trong tab Nhớ và `WordMiniPop` — không mất dữ liệu,
> chỉ không đưa lên **gạch chân**.
>
> **Vì sao không chọn ② `0,5×recency + 0,5×accuracy`:** đo được — từ `accuracy = 0,4` **vừa ôn
> xong** cho `0,5×1 + 0,5×0,4 = 0,70` = **"vững"**. Từ vừa ôn thì luôn xanh, bất kể sai bao
> nhiêu ⇒ gạch chân gần như **một màu**. Vẽ ra cũng bằng không.
>
> > ### Chuẩn hoá Unicode: **14 ca thường theo mô phỏng Python · 16 cặp chính sách** (chưa test Dart)
>
> Prompt v1–v3 ghi `normalize()` — **không tồn tại** trong Dart core. Hàm có sẵn
> `ShadowingTextScorer.composeNfc` (bảng tay **251 cặp**) đo trên **76 đầu vào**
> (`python3 tool/do_nfc_viet.py` — **6 nhóm biến âm × (5×2+1) + 2 nhóm i/y × 5 = 76**;
> **không** `8×5×2`=80, **không** `9×5×2`=90, **không** `6×5×2+3×5×1`):
>
> | | |
> |---|---|
> | **(1) canonical reordering** | **14 ca lệch NFC theo mô phỏng Python** (`tool/do_nfc_viet.py`), chưa chạy Dart: `ậ ặ ệ ộ` (nặng 220 sau mũ 230) + `ờ ớ ở ỡ ợ ừ ứ ử ữ ự` (thanh 230 trước móc 216) |
> | **(2) hai dấu cùng ccc** | **16 cặp ↔ 16 ký tự**: `ằ ắ ẳ ẵ ầ ấ ẩ ẫ ề ế ể ễ ồ ố ổ ỗ` — Unicode **không** tương đương, gộp là **quyết định của In4Up**, không phải NFC |
> | **Bảng đã đủ chưa?** | **ĐÃ ĐỦ** 10 cặp `ơ`/`ư`+thanh ở `:275–284`. Tôi từng khai "thiếu 10 cặp" — **SAI** |
> | **Gốc** | móc `U+031B` ccc **216** · nặng `U+0323` ccc **220** · **mũ/trăng/huyền/sắc/ngã/hỏi đều ccc 230** ⇒ Unicode **không sắp lại** ⇒ cả hai thứ tự đều là input hợp lệ; bảng chỉ có dạng "biến âm trước" |
>
> **Ba lần tôi khai sai, cùng một chỗ:** (1) *"NFC và NFD ra hai khoá khác nhau"* — sai, NFD chuẩn
> đi qua đủ · (2) *"thiếu 4 tổ hợp"* — chỉ là phần **nhìn thấy** khi thử NFD chuẩn; con số **30** từng nêu cũng đã rút · (3) *"gọi `composeNfc` hai lượt là đủ"* — **sai**: lặp không tạo ra phép gộp mà bảng
> không có (`ê`+`U+0323` vẫn rời sau 3 lượt).
>
> **14 ca canonical-reordering — phương án A/B/C CHƯA được chọn; khuyến nghị của tôi là B (hàm cục bộ, KHÔNG đổi hàm dùng chung), chờ owner quyết** (chi tiết:
> `docs/Bangiao/BAN-GIAO-READ-RECALL-2026-12-11.md` mục 4). **Chưa sửa `lib/` — chưa có số 0 nào để báo.** Chỉ đo được tập hỏng trên 8 nhóm chữ Việt: **76 đầu vào (CHỮ THƯỜNG) · 14 lệch (1) · 16 cặp (2)** — **chữ HOA cũng 14 lệch ⇒ 28 ca cả hai kiểu chữ**. **0/146** ký tự là con số của một script cũ **đã bị rút** — không dùng. Ký tự
> Việt hoa/thường · **0** từ thật. Test phải quét **76 đầu vào**, không phải 4 từ.
>
> **⚠️ Đính chính lần NĂM — sai về CHUẨN, không phải về số.** Tôi gọi các cặp cùng-ccc là *"sửa NFC"*.
> **Không phải.** `NFC('e\u0301\u0302') = 'é\u0302'`, **không** phải `ế` — sắc và mũ cùng ccc 230
> nên Unicode **giữ nguyên** thứ tự. Hai thứ tự **không tương đương chuẩn tắc**.
> ⇒ **16 cặp cùng-ccc** là **chính sách so khớp tiếng Việt riêng**: phạm vi **hữu hạn**, **đổi cách so khớp**
> (`é`+mũ so bằng `ế`), ảnh hưởng **hàm dùng chung** của shadowing. Tên đúng:
> `vietnameseMatchKey()`, **không** `normalizeNfc()`. **Chưa vào `lib/`**, **chưa test Dart**.
> **76 ca** (8 nhóm chữ Việt hợp lệ) **không** chứng minh đúng cho toàn bộ Unicode.
>
> **Đề xuất (chờ owner chốt, không tự quyết):** tô gạch chân theo **`recency`** —
> `exp(−0,693 × giờ / halfLife)`. Nó **đã tự chuẩn hoá**: so thời gian trôi với **nhịp riêng
> của chính stage đó** (seed 1 h · sprout 8 h · tree 24 h · branch 72 h · bud 168 h · bloom 720 h),
> nên **6/6 stage đi qua đủ ba vùng** bằng cùng một thang. Mất: không phản ánh `accuracy` —
> từ ôn sai nhiều lần nhưng vừa ôn thì vẫn xanh. Đánh đổi này phải nói ra, không giấu.

### Phát hiện 2 — quãng nhớ không phải màu thứ tư

`ColorMode` hiện có bốn giá trị `{không màu · loại từ · CEFR · độ khó}`, và code **đã tự chặn xếp chồng**:

> *"A single secondary signal, never recall + difficulty stacks."* — `colored_text_widget.dart:671`

Đó là trực giác đúng, và nó dẫn tới kết luận khoá học:

| | Loại từ · CEFR · độ khó | **Quãng nhớ** |
|---|---|---|
| Thuộc về | **từ** | **người học** |
| Bản chất | thuộc tính tĩnh | **trục thời gian** |
| Đổi khi | tra cứu | mỗi lần ôn |

⇒ Quãng nhớ **thay thế** cả ba khi bật. Không xếp chồng. Không phải "màu thứ tư" — mà là **chế độ nhìn khác**.

### Phát hiện 3 — không hiện % trên từng từ

Hiện 100 con số cùng lúc là **nhiễu**, phá chánh định, và biến việc đọc thành việc đọc số.

**Đúng:** **gạch chân** theo ba vùng, và để số hiện khi chạm.

```
vững          ≥ 70%    gạch xanh  (mảnh, nhạt)
đang phai     40–70%   gạch vàng  (vừa)
sắp quên      < 40%    gạch đỏ    (đậm hơn)
```

Mắt đọc chữ, **không đọc số** — nhưng vẫn thấy cái nào đang phai. Đó là "sống động" mà không ồn.

**Vì sao gạch chân, không phải nền:**

| | Gạch chân | Nền (đổi nền shell) |
|---|---|---|
| Code mới | **0** — `WordColorStyle.underline` đã có | phải thêm tầng thứ tư vào `BackgroundDarkness` |
| Tương phản | không đổi nền ⇒ không đo lại | 3 tầng × 5 màu tab × màu phụ, có test riêng |
| Tầng nghĩa | trạng thái của **từ** | không gian của **tab** |
| Rủi ro | không | trộn hai tầng ⇒ lặp lại đúng lỗi "trỗi" |

> **Nền là không gian của tab. Quãng nhớ là trạng thái của từng từ.**
> Cho trạng thái chiếm nền = hai thứ khác tầng nằm cùng tầng.

Xung đột với ngữ pháp (cũng gạch chân) được giải bằng **thứ tự lượt**: khi bật quãng nhớ, quãng nhớ thắng; ngữ pháp tự ẩn — nó đã có cửa riêng ở Hiểu. Code đã có cờ `hasNestedUnderline` cho đúng tình huống này.

### Bảng chuyển chỗ — dựa vào đầu ra, không dựa thói quen

| Cái phụ | Đang ở | **Nên về** | Vì sao |
|---|---|---|---|
| TTS tạm → file âm | Đọc | **giữ** — nút "nghe đoạn này", không thành tab | đó là cùng một việc nhìn, khác kênh |
| Dịch · phiên âm · CEFR | Đọc | **giữ** — thuộc về TỪ, trong bảng nhỏ | hiện ngay tại chỗ chạm là đúng |
| **Phân tích ngữ pháp** | Đọc (ẩn) · Hiểu | **Hiểu** | "cấu trúc gì" là câu hỏi xử lý, không phải câu hỏi đọc |
| **Tạo lời từ âm** | Nghe | **GIỮ ở Nghe** + mở được ở Đọc bằng một bản ghi | cùng `ContentId.audioFingerprint` ⇒ cùng một `.lrc`; cầu đã có tiền lệ (`CabinReadBridge`, `YtReadBridge`) |
| **Quãng nhớ theo từ** | Nhớ (chỉ số) | **Đọc** (trên chữ) + **Nhớ** (phiên ôn) | đọc là lúc tiếp xúc nhiều nhất; nhớ là lúc quyết định |

### Đính chính — tạo lời không phải "cái phụ", mà là bản thể thứ hai

Ở bản nháp đầu, dòng *"tái tạo chữ từ âm"* bị xếp vào cột **nên chuyển sang Đọc**. Sai. Nó không phải một tính năng phụ — nó là **cùng một nội dung được nhìn bằng mắt thay vì nghe bằng tai**.

```
ContentId.audioFingerprint(filePath, fileSize, durationMs)  →  cùng fingerprint  →  cùng bản ghi .lrc
```

Và repo đã có **hai** cầu làm đúng việc này, cùng một pattern:

| Cầu | Đưa gì vào Đọc | Đường đi |
|---|---|---|
| `CabinReadBridge` | `.lrc` phiên Cabin | `TextProvider.loadTextFile` → `RecentFilesService` → `ShellNavigationRequest.openRead()` |
| `YtReadBridge` | phụ đề + audio YouTube | + `PlayerProvider.loadSong` (phát song song) |

⇒ **Một bản ghi, ba cửa.** Không chuyển, không nhân đôi. Thiếu đúng **một hàm bắc cầu dùng chung** cho mọi bản ghi (không chỉ Cabin/YouTube).

### Đính chính 2 — che chữ đã có nút, nhưng bị chôn

`KaraokeSettingsSheet.show()` đã có `_LayerVisibilitySegmented` cho **Bản gốc** và **Bản dịch**, kèm ba preset có tên: **Song ngữ** · **Luyện nghe** (mờ) · **Chép chính tả** (ẩn). Nút mở là `Icons.tune` trong rèm lời — **hai lần chạm, icon vô danh**.

Đây đúng bệnh của ngữ pháp: năng lực có, tên có, preset có, nhưng nằm sau một icon không nói gì. Sửa không phải viết thêm — **nâng lên một chạm** (một nút cạnh dòng đang phát, xoay `SubtitleVisibility.next`).

### Hiểu = 4 câu hỏi + một người để hỏi

Code đã tự viết đúng nguyên tắc, trong `understand_ai_context.dart`:

> *"AI là **action**, không phải mode thứ ba."*

Ba hàng rào đã có: context **chỉ chứa văn bản** (không audio, không lịch sử), cắt theo ngân sách `600 / 1200 / 1600` ký tự, và `_ContextPreviewCard` hiện **nguyên văn** trước khi gửi.

**Còn thiếu:** kết quả câu 4 (*nhớ bằng gì*) phải **rơi vào phiên ôn**. Không có thẻ ôn thì hỏi AI là tạo nhiệt — η của Hiểu bằng 0.

### "Tham" làm η tụt — ba dấu hiệu, cả ba đều đang có

| Dấu hiệu | Ở đâu | Nên làm gì |
|---|---|---|
| 12 nút trên một thanh | `read_top_bar.dart` | không thêm nút; gom về dock |
| Năng lực có, không ai tới | ngữ pháp sau nút ẩn | chuyển cửa → Hiểu |
| Tên có, nút vô danh | che chữ sau `Icons.tune` | nâng lên một chạm |

Ngược lại, **quãng nhớ** là "tham" đúng cách: thuật toán đã có, chỉ chưa vẽ — việc rẻ nhất và đổi trạng thái nhiều nhất.

> **Luật giai đoạn này:** một vòng lặp chỉ nhận **một** thay đổi hình. Muốn thêm cái thứ hai thì bỏ cái thứ nhất. Đó là γ.


### Đính chính 3 — Đọc **cũng có** "che", nhưng che **lớp phụ**

Owner chỉ ra: *"trong tab đọc vẫn có mục đọc chữ tức âm thanh, thì việc ẩn chữ hay bản dịch cũng có giá trị tương đương, vốn dĩ nó đã tồn tại sẵn ở tab đọc rồi."*

Đúng một nửa — và nửa đúng đó quan trọng. Đo trong code:

| | Che lớp **phụ** (bản dịch) | Che lớp **chính** (chữ gốc) |
|---|---|---|
| **Đọc** | ✅ `TranslationDisplayMode {hidden·stackedBelow·sideBySide·mixed8020}` + `blurTranslations` (long-press nút dịch ở dock; `translation_toolbar.dart:140` nút «Làm mờ bản dịch»; lưu bền `read_blur_translations`) | ❌ **không có** — và không nên có |
| **Nghe** | ✅ trục «Bản dịch» (`SubtitleVisibility`) | ✅ trục «Bản gốc» |
| **Hiểu** | ✅ pill riêng (`translationOverride`) | ❌ **bị chặn bằng code** |

Hàng cuối là chỗ đáng chú ý nhất: `lib/screens/understand_mode/models/sentence_inspector_logic.dart` có **«Chốt chặn #2»** — `resolveUnderstandKaraokeStyle()` **luôn** ép `sourceVisibility = SubtitleVisibility.clear`:

> *"Dòng gốc LUÔN hiển thị rõ để các preset ẩn hoặc làm mờ bên Tab Nghe không bao giờ làm trống hay nhoè Tab Hiểu."*

Tức là nguyên tắc này **đã được viết sẵn trong code**, chỉ chưa được phát biểu thành lời.

### Luật ba lớp — che lớp phụ được ở mọi tab, che lớp chính chỉ ở nơi có kênh khác gánh

```
che lớp PHỤ   (bản dịch / nghĩa)   →  hợp ở MỌI tab: nó chỉ HOÃN phần trợ giúp
che lớp CHÍNH (chữ gốc / câu)      →  chỉ hợp khi có KÊNH KHÁC đang gánh việc
```

- **Nghe**: che chữ gốc ⇒ tai vẫn gánh ⇒ hợp.
- **Hiểu**: che chữ gốc ⇒ không còn gì để hỏi ⇒ **đã bị code chặn**.
- **Đọc**: che chữ gốc ⇒ **tắt chính cái cửa** ⇒ không hợp.

Còn che bản dịch ở Đọc thì ngược lại: chữ vẫn đọc được, chỉ hoãn phần cho không — **đúng**.

### Một chỗ đang lệch: chip «Luyện nghe» ở tab Đọc

`read_bottom_dock.dart` và `read_top_bar.dart` đều có chip **«Luyện nghe»**. Nhưng nó **chỉ** làm ba việc:

```dart
tp.setTranslationDisplayMode(TranslationDisplayMode.stackedBelow);
tp.setBlurTranslations(true);
controller.toggleAutoSync();      // ← chỉ là TTS cuộn theo dòng
```

**Không có gì liên quan đến nghe.** Tên gọi hứa một việc, nút làm việc khác. Đây đúng là **λ cao · η thấp** ở dạng nhỏ nhất: người dùng bấm "Luyện nghe" mà không nghe gì thêm.

> **Sửa:** đổi tên thành **«Tự dịch trước»** (đúng việc nó làm), nhường chữ "Luyện nghe" cho nơi thật sự nghe. Đồng thời gộp hai chip trùng (top bar + dock) về một.


### Gộp cụm bản dịch — owner chốt (2026-12-11)

Owner: **"CÓ nên gộp."**

Đo trong tab Đọc: **bốn** chỗ nói về bản dịch, và **hai** trong đó là preset trùng ý nhau:

| Chỗ | Nhãn nói gì | Thao tác thật |
|---|---|---|
| chip «Đọc song ngữ» | hiện bản dịch | `stackedBelow` + `blur=false` |
| chip «Luyện nghe» | **nghe** | `stackedBelow` + `blur=true` + autoSync |
| long-press nút dịch | *(không nhãn)* | bật/tắt `blur` |
| sheet «Bố cục đọc» | Ẩn · Dưới · Cột · Trộn + switch mờ | gốc — **giữ** |

Hai chip đầu **là cùng một biến** (`blurTranslations`) mặc hai cái tên. Không ai đoán được bấm cái nào ra cái gì.

**Cụm gộp — ánh xạ 1:1, không thêm trạng thái:**

| Nấc | = code hiện có | Nghĩa với người học |
|---|---|---|
| **rõ** | `stackedBelow` + `blur=false` | đọc song ngữ |
| **mờ** | `stackedBelow` + `blur=true` | tự dịch trước — **nấc học** |
| **ẩn** | `hidden` | đọc thuần ngoại ngữ |

Ba nấc **không phải ba biến mới** — chỉ là ba tổ hợp của hai biến đã có. Vậy đây là **gộp điều khiển**, không gộp engine (đúng D12).

**Cái gì không gộp:** `sideBySide` (cột) và `mixed8020` (trộn) là **trục khác** — bố cục, không phải độ hiện của lớp phụ. Hiếm dùng, ở lại sheet «Bố cục đọc». Nhét chúng vào cụm ba nấc là biến một quyết định thành năm.

> **Kết quả:** 4 chỗ → **1 cụm 3 nấc** trên màn hình + 1 sheet cho trường hợp hiếm. Bớt đúng **một quyết định mỗi lần mở tab**, và bớt luôn nhãn nói dối («Luyện nghe»).

**Ràng buộc khi code:** `blurTranslations` phải **tự tắt** khi chọn `hidden`; chọn **rõ** từ trạng thái ẩn phải **về `stackedBelow`**. Không thì sẽ có trạng thái thứ tư không ai chọn được — đúng lỗi migrate bool → trục đã gặp ở `karaoke_settings_provider`.

**Vị trí (owner chốt): "Nên dưới."** Cụm đặt **ngay dưới khối bản dịch** — nó là *trạng thái của nội dung đang đọc*, không phải *điều khiển của màn hình*; đặt dưới thì thấy nấc nào đang bật mà không phải nhớ.


### Nguyên tắc chọn chỗ

> **Không chuyển thứ đang làm đúng việc — chỉ chuyển thứ đang làm sai cửa.**
> Quãng nhớ sai cửa (nằm trong Nhớ, không nằm trên chữ). Ngữ pháp sai cửa (nằm sau nút ẩn ở Đọc).
> Còn tạo lời, karaoke, che bản dịch **đang đúng cửa** — chỉ thiếu dây nối, và nút nằm quá sâu.
>
> **Và:** che **lớp phụ** thì hợp ở mọi tab; che **lớp chính** thì chỉ ở nơi có kênh khác gánh — code đã chặn đúng ở Hiểu (`resolveUnderstandKaraokeStyle`), và Đọc chưa bao giờ làm sai.

### Vì sao ngữ pháp "ít người tiếp cận"

Owner nói đúng: *"phân tích ngữ pháp có nhưng chưa nổi bật, ít người tiếp cận do nút ẩn"*. Đây là **điện trở R-type**: năng lực có, nhưng **nằm sau một nút ẩn** — nên η của nó gần bằng 0 dù chất lượng cao. Sửa không phải làm nó to hơn, mà **đưa nó về đúng cửa** (Hiểu) nơi người dùng đã đang hỏi câu đó.

---

## 15b. Shell thật — 5 tab, và "3 pha" không phải thanh thứ hai

### Đo từ code (không phỏng đoán)

`lib/screens/main_shell.dart:134`:

```dart
enum _PrimaryTab { home, listen, read, understand, remember }
```

Cả `_buildBottomNav()` (điện thoại) và `_buildSideRail()` (tablet) đều dựng **đúng 5** `BottomNavItem` từ enum này, cùng màu từ `core/theme/tab_palette.dart`:

| Tab | Icon | Màu | Ghi chú |
|---|---|---|---|
| Home | `home_outlined` | `#979797` xám trầm | ngoài vòng |
| Đọc | `menu_book_rounded` | `#419DE2` | |
| Nghe | `library_music_rounded` | `#A886E1` | |
| Hiểu | `lightbulb_outline` | `#C38D17` | |
| Nhớ | `psychology_outlined` | `#4BA964` | badge số đến hạn (`computeUnifiedRememberCounts`) |

`_listenFirst` chỉ **đảo vị trí 2 và 3** — không thêm tab, không đổi màu.

### Vậy "3 pha" là gì

**Là cách đọc năm tab, không phải một hàng nút nữa.**

| Pha | Tab nằm trong | Nghĩa |
|---|---|---|
| **IN** | Đọc · Nghe (+ Xem) | đưa nội dung vào qua mắt/tai |
| **4** | Hiểu | bốn câu hỏi |
| **UP** | Nhớ (+ Nói · Viết) | recall, interval đổi |
| *(ngoài vòng)* | Home | **gương**, không phải một pha |

### Lỗi đã mắc — và sửa

Bản mẫu đầu (`docs/visual/prototype/index.html`) vẽ hàng **IN · 4 · UP** thành một thanh điều hướng **ngay trên** nội dung. Hệ quả: mỗi màn hình có **hai** thanh — đúng thứ D12 cấm, và đúng lỗi D8 đã chỉ ra với 4 nền (*biến một chiều phân tích thành một chỗ để bấm*).

**Sửa:** 3 pha chỉ được xuất hiện ở **hai nơi**:
1. **Nhãn nhỏ** dưới tiêu đề tab đang mở (`IN · Đọc`).
2. **Màn Home** như một tấm gương.

> **Pha là nhãn, không phải cửa.** Thêm cửa cho pha = thêm một tầng điều hướng cho thứ không phải đích đến.

### Bảy cửa cũ không phải bảy chỗ — mà là bảy cách gọi năm chỗ

| Cửa cũ | Nay | Thay đổi thật |
|---|---|---|
| Đọc | tab 2 | giữ |
| Nghe | tab 3 | giữ |
| **Xem** | `_listenModeIndex == 2` | đã đúng sẵn — chỉ chưa ai gọi tên |
| Hiểu | tab 4 | + 4 câu hỏi |
| Nhớ | tab 5 | + gộp 2 ngăn (D12) |
| **Nói** | trong Hiểu | shadowing (D15) |
| **Viết** | trong `write_studio_screen.dart` | đã ở tab Đọc |

⇒ **Không cần xây gì mới.** Chỉ cần thôi gọi tên trùng.

### Bỏ Home — owner chốt (2026-12-11)

Owner: **"Bỏ tab home, hiện nó có các mục quan trọng nhất là tìm kiếm, đăng nhập, setting tổng thêm model."**

Đo `home_screen.dart` — đúng bốn thứ đó, không hơn:

| Home đang giữ | Code |
|---|---|
| Tìm kiếm | `showQuickSearchSheet()` · key `home-quick-search` |
| Quản lý Model AI | `SttModelSettingsScreen` · key `home-model-ai` |
| Đăng nhập | `_FirebaseAuthButton` → `AuthService().signInWithGoogle()` |
| Cài đặt tổng | `ShellUiSettingsScreen` (shell: `_openShellUiSettings`) |
| **Tiếp tục học** | `ContinueLearningCard` |

**Kết luận:** bốn thứ đầu là **công cụ của vỏ máy** — chúng không đổi trạng thái hiểu biết, nên **không xứng một tab** và **không thuộc một pha**. Chúng cần **một cửa**, có mặt ở mọi tab.

**"Tiếp tục học" không vào cửa** — nó không phải công cụ. Nó về đúng cửa của nó: dải **đang dở** ở đầu tab **Đọc** và tab **Nghe**. Dữ liệu đã là thật (`PlayerProvider` / `TextProvider` / `VocabularyProvider`), nên nó không cần một trang riêng để tồn tại.

| | Trước | Sau |
|---|---|---|
| Nav | 5 tab | **4 tab** (Đọc · Nghe · Hiểu · Nhớ) |
| Công cụ | rải trong Home | **1 cửa ⚙** trên appbar, mọi tab |
| "Tiếp tục học" | thẻ hero ở Home | **dải "đang dở"** đầu Đọc/Nghe |
| Lần chạm để học | mở app → Home → bấm | mở app → **thẳng Đọc** |

> **Rủi ro còn lại:** cửa ⚙ phải dễ thấy. Nếu ẩn quá, người dùng mới sẽ không tìm ra **đăng nhập** và **model** — hai thứ không thể đoán.

> **Một chỗ đang lệch:** nút ⚙ trong shell hiện chỉ mở qua `handleTool('shell_ui_settings')`. Muốn cửa có ở mọi tab thì ⚙ đó phải là **cùng một cửa** — không thêm nút thứ sáu.

### Bản mẫu

`docs/visual/prototype/shell/index.html` — **bốn tab thật** (Đọc · Nghe · Hiểu · Nhớ) + cửa ⚙ trên appbar, màu thật, thứ tự thật, bấm được cả bốn màn. Bản `prototype/index.html` giữ lại làm **ví dụ về cái sai** (có banner cảnh báo).

---

## 15c. Từ vựng mặt bằng — và chỗ hai chữ cũ đá nhau (owner hỏi 2026-12-11)

> *"Pha là nhóm như các khu nhà bếp, phòng khách, phòng ngủ. Còn cửa là lối vào, còn lại là nền là căn phòng. Nơi không cần để bottom điều hướng?"* — owner

### Va chạm phải xử lý trước khi dạy lại chữ

| Chữ | Nghĩa trong §10–§12 (cũ) | Nghĩa owner đang dùng |
|---|---|---|
| **nền** | **lớp hỗ trợ ẩn** — "Bốn nền không làm cửa" | **căn phòng** — chỗ để đứng |

Hai câu "bốn nền **không làm cửa**" (§10) và "bốn **phòng** là nền của app" (§15b) là **hai điều trái nhau** nếu đọc liền. **Chốt: tách đôi.** Giữ chữ **lớp nền** cho nghĩa §10; dùng chữ **phòng** cho nghĩa owner.

### Năm từ, năm chức năng

| Từ | Là gì | Dấu hiệu nhận ra | Nút thanh dưới? | Trong In4Up |
|---|---|---|---|---|
| **Phòng** | Chỗ để đứng, có trạng thái tồn tại lâu | Vào là có việc ngay; rời rồi về vẫn đúng chỗ dở | **Có — 1 nút** | Đọc · Nghe · Hiểu · Nhớ |
| **Pha** | Nhãn nhóm các phòng | Luôn phải nói "gồm phòng nào" | **Không bao giờ** | IN · 4 · UP |
| **Cửa** | Lối vào một phòng — một động từ, một lần chạm | Bấm xong là đã **ở trong** phòng; không có màn hình riêng | Không | ⚙ · Xem · Nói · Viết |
| **Đường** | Lộ trình nối phòng / quay về chỗ dở | Hiện thành gợi ý, tiến trình | Không | Đọc → Hiểu → Nhớ · dải "đang dở" |
| **Phụ nền** | Đồ nội thất trong một phòng | Đổi tham số, đóng lại về đúng phòng | Không | Che bản dịch 3 nấc · tốc độ |

> **Ba câu chốt:** Phòng là **nơi**. Cửa là **lối**. Pha là **nhãn**. Chỉ **nơi** mới có nút ở thanh dưới.

**Chỗ owner đang lẫn:** *"phụ nền"* không phải một loại phòng — nó là **đồ đạc bên trong** phòng. Ghế trong phòng khách không phải phòng khách thứ hai. *"Phòng cụt"* thì vẫn **là** phòng, chỉ thiếu lối ra — khiếm khuyết về **đường**, không phải về bản chất.

### Ba kiểu chết

| Kiểu | Bản chất | Sửa |
|---|---|---|
| **Hành lang** (Home cũ) | Không phải phòng — đồ đạc duy nhất là các cửa | **Xoá** |
| **Phòng cụt** | Phòng thật, một cửa, không lối tiếp | **Mở thêm cửa** |
| **Ngõ cụt** | Đường kết thúc không để lại ký ức | Không phải lỗi — nhưng phải **thấy** |

### Phép thử một câu — dùng được cho mọi thứ về sau

> *"Đặt nó lên thanh dưới, người dùng bấm vào rồi **làm gì tiếp**?"*
> Có việc ngay ⇒ **phòng**. Phải bấm thêm ⇒ **cửa**. Không có gì ⇒ **đừng dựng**.

Home chết đúng ở câu này: bấm Home → vẫn phải bấm tiếp. **Một phòng mà đồ đạc duy nhất là bốn cánh cửa thì không phải phòng — đó là hành lang.**

### Nơi không cần thanh điều hướng dưới

Màn con (chi tiết một từ/câu/chương) · toàn màn hình (karaoke · Xem · shadowing) · sheet / phụ nền · đăng nhập · khi bàn phím mở · Home.

Lý do chung: thanh dưới trả lời *"tôi đang ở đâu"* và *"đi phòng khác bằng cách nào"*. Chỗ nào không cần hai câu đó thì không cần thanh dưới — và ở màn con, thanh dưới còn **gợi ý sai** rằng nhảy ngang được trong khi người dùng đang xem chi tiết.

> **Ngoại lệ có thật:** thanh dưới của shell là `Column` gồm **mini player** (SHELL-MINI-002) **+** thanh tab. Mini player không phải phòng thứ năm — nó là **cửa quay lại việc đang dở**. Trên `DeviceClass.large`, bốn phòng thành **rail dọc**: vẫn bảng nút, chỉ đổi hướng.

### Hai câu còn mở — không tự quyết

1. **"Tra từ" khi đang đọc** — phụ nền (sheet trong Đọc) hay cửa sang **phòng Từ vựng**? Đây là câu quyết định **có phòng thứ năm hay không**.
2. **Nhớ có đang là phòng cụt không?** Ôn xong thì đi đâu? Nếu chỉ có Back ⇒ vi phạm "phòng phải có lối ra".

**Bản mẫu:** `docs/visual/plan/index.html` — mặt bằng SVG + **máy phân loại 6 nhánh** + 13 thẻ tự kiểm (bấm được).

---

## 15d. Gương đi đâu khi Home mất — chín khối, bốn tầng (owner hỏi 2026-12-11)

> *"Nếu không có home thì gương hồi nãy các thông số đó nằm đâu?"* — owner

**Tự sửa:** §15b và D19 nói Home chỉ giữ **4 công cụ**. Không đủ. Đo lại `home_screen.dart` :83–175, Home có **chín khối**; và **"gương soi g" của §7 chưa hề tồn tại trong code** — đó là đề xuất.

### Chín khối → bốn tầng

| Khối | Đo gì | Tầng | Đi đâu |
|---|---|---|---|
| Glass header + 4 công cụ | trạng thái vỏ máy | **cửa** | Cửa ⚙ mọi tab (D19) ✅ |
| `ContinueLearningCard` | nội dung đang dở | **đường** | Dải "đang dở" đầu Đọc + Nghe ✅ |
| `LearningGoalCard` | `dueCount` | **đường** | Đầu Nhớ — *cần làm* |
| I4U AI + Gợi ý nhanh | trao đổi AI | **cửa** | Ô AI trong Hiểu (D15) |
| "Sưu tầm quanh tôi" + FAB micro | nạp từ mới | **cửa** | Cửa ghi trên appbar của Đọc — một sheet |
| Strip Viết · Nói · Xem | — | **cửa** | Đã có trong Đọc/Hiểu/Nghe, nếu giữ 2 chạm |
| `FocusStreakCard` | `streak` | **lớp nền** | Quạt gấp đầu Nhớ |
| `MemoryGardenCard` | khu vườn ký ức | **lớp nền** | Quạt gấp đầu Nhớ |
| `KnowledgeGraphPreview` | bản đồ hiểu biết | **lớp nền** | Quạt gấp đầu Nhớ |
| *(gương λ·n·γ·η — chưa tồn tại)* | — | **lớp nền** | **Quạt gấp đầu Nhớ** |

> **Bảy trong chín khối không cùng bản chất** ⇒ không thể "dời Home vào một tab". Nhét chúng vào một chỗ là **dựng lại Home dưới tên khác**.

### Ba lựa chọn

| | Cách | Phán |
|---|---|---|
| ① | Giữ Home làm tab "Hồ sơ" | ❌ vẫn là phòng không có việc làm ngay = **phòng cụt** |
| ② | Thêm tab thứ năm "Tiến độ" | ❌ quay lại 5 tab, và tab này chỉ để xem |
| ③ | **Gương tan vào Nhớ** | ✅ không thêm phòng, không mất khả năng tự thấy |

**Lập luận theo D20:** gương không có việc làm ngay ⇒ không phải **phòng**; không phải một động từ trên nội dung ⇒ không phải **cửa** ⇒ nó là **lớp nền**. §12 đã chỉ đúng chỗ: **quạt gấp, đầu Nhớ, ngay dưới CTA ôn**.

**Nhớ đã chứa đúng loại số này:** `RememberWorkspaceHeader` hiện `dueCount` + `totalWords`; `RememberSanctuaryBar` hiện `wordsCount` · `reciteCount` · `soundCount`; đã có `onOpenStats` / `onOpenTimeline` / `onOpenMap`.

> Nhà không có phòng gương soi — **gương treo ở chỗ người ta đã đứng**.

### Ba thứ phải giữ, nếu không gương chết im

1. **Gấp mặc định, không badge, tự nhớ trạng thái** (§12). Bung sẵn = cửa thứ tư.
2. **Đặt ngay dưới CTA ôn**, trên danh sách nội dung.
3. **Phải có một câu phán** ("n tốt, λ thấp, η thấp…") — không chỉ bốn con số. *Số không tự nói; câu mới là gương.*

### Chỗ dễ hỏng nhất: cái tên

Gương nằm sau tab tên **"Nhớ"** — nhưng "Nhớ" hứa **ôn từ**, không hứa **con số của tôi**. Người dùng sẽ không đi tìm.

| Tên | Hứa gì | Phán |
|---|---|---|
| **Nhớ** | ôn từ | gọn, nhưng gương khó thấy |
| **Tôi học được gì** | kết quả của tôi | hứa đúng — nhưng 4 chữ trên tab |
| **Thành quả** | kết quả | trung tính, 2 chữ |

**Chờ owner chốt.** Đổi tên tab kéo theo l10n + icon, nên không tự quyết.

### Điều chỉnh D19

D19 chỉ nói **bỏ Home**, không nói gì về **khả năng tự thấy**. Đó là lỗ hổng. §15d vá: *bỏ Home là bỏ **một trang**, không phải bỏ **khả năng tự thấy***.

**Bản mẫu:** `docs/visual/mirror/index.html` — so sánh Home cũ vs Nhớ mới, khối gương gấp/bung được.

---

## 16. Nghịch lý cao nhất

| Bậc | Buông gì | γ |
|---|---|---|
| Thấp | thói quen xấu | nhỏ |
| Trung | bản sắc cũ | trung |
| Cao | chấp thủ vào ngã | lớn |
| Tối cao | cả người phá hủy | ln γ → ∞ |

> Kinh tế học: *muốn tăng trưởng, phải chấp nhận phá hủy.*
> Dhamma: *muốn giải thoát, phải buông cả con đường giải thoát.*

Đây là điểm kinh tế học dừng lại và Dhamma đi xa hơn.

---

---

---

---

## Tổng kết — một công thức, vạn ứng dụng

| Với | g | λ | n | γ |
|---|---|---|---|---|
| Quốc gia | thịnh vượng dài hạn | giáo dục & tự do học thuật | lực lượng R&D | dám đổi mô hình |
| Cá nhân | trưởng thành | tần suất học mới | thời gian đầu tư | dũng cảm rời vùng an toàn |
| Người tu | tiến hóa tâm | Chánh niệm & Tuệ căn | tinh tấn thực chất | buông xả & vô ngã |
| **In4Up** | **người học tiến bộ thật** | **chất tính năng + tri thức nền** | **deep work · KnowledgeUnit** | **dám xóa · giúp user buông** |

**Mokyr:** tri thức nền tảng là điều kiện bứt phá.
**Aghion–Howitt:** phá hủy dũng cảm là động cơ tiến hóa.
**Đức Phật:** *"Hãy tự mình thắp đuốc lên mà đi"* — λ cao nhất, n kiên định nhất, γ sâu xa nhất.
**Bóng đá:** một cái gôn, vô số đường đi, vài điện trở — ngôi sao là người mọi đường đi đều quy về gôn.

> **Không có tăng trưởng thực sự nào — của quốc gia, của cá nhân, của người tu, hay của một app học tập — mà không đi qua cửa của sự buông bỏ.**

---

### Liên kết

- ADR: [`docs/adr/0102-nobel-g-formula-eta-va-in4up-pipeline.md`](../adr/0102-nobel-g-formula-eta-va-in4up-pipeline.md)
- Bản trực quan (13 slide): [`docs/visual/nobel-g/`](../visual/nobel-g/)
- **Bản mẫu bấm thử:** [`docs/visual/prototype/index.html`](../visual/prototype/index.html) — chạy `python3 -m http.server 8090 --bind 0.0.0.0 --directory docs/visual/prototype`
- Thẻ KANBAN: `NOBEL-ETA-001` · `NOBEL-RES-001` · `NOBEL-UI-001`
- Ràng buộc: [`AGENTS.md`](../../AGENTS.md) · [`docs/GOVERNANCE.md`](../GOVERNANCE.md)
