# ĐỀ XUẤT (nháp) — Công thức g = η·λ·n·ln(γ) làm bộ não phát triển In4Up

- **Date:** 2026-12-11
- **Status:** **BẢN NHÁP — KHÔNG PHẢI ADR ĐÃ ĐÁNH SỐ.** Số hiệu `0102` **chưa được cấp**;
  #364 · THƯ-20 · `VOCAB-CUTOUT-FIX-002` cũng đang đề nghị số 0102. HUB quyết số và chỉ mục sau.
  **Chưa được duyệt.** **Không code app** theo tài liệu này.
- **Branch:** `arena/15fe4d7b-in4up`
- **Bộ tài liệu trực quan:** `docs/visual/nobel-g/` (12 slide, `index.html`, `README.md`)
- **Tài liệu chiến lược:** `docs/strategy/NOBEL-G-FORMULA.md`
- **Amends:** không sửa ADR nào. **Ràng buộc bởi** `AGENTS.md` (7 golden rules) và ADR-0041 / 0096 / 0099.
- **Scope:** tài liệu + thẻ KANBAN. **0 dòng code sản phẩm.**

## Context

Ba nguồn gặp nhau:

1. **Cẩm nang Nobel Kinh tế 2025** (Mokyr: tri thức hữu dụng + môi trường mở; Aghion–Howitt: phá hủy sáng tạo) — công thức `g = λ · n · ln(γ)`.
2. **Dhamma** — Văn–Tư–Tu (Suta/Cintā/Bhāvanā-maya-paññā), Tuệ căn / Tinh tấn / Buông xả.
3. **Thực trạng In4Up** — `lib/` 476.069 dòng · 1.131 file Dart · 306 thẻ KANBAN · 117 thẻ đang làm dở · 7 mode Studio.

Owner nhận xét công thức có **tương quan chính–phụ**: nguyên lý là cái gôn (bất biến), kỹ thuật là đường đi (khả biến), và có những chỗ năng lượng bị tiêu tán thành nhiệt — **điện trở**. Từ đó phát sinh biến thứ tư `η`.

Owner cũng đặt hai câu hỏi kiến trúc:
- `Văn–Tư–Tu` có phải **đầu vào – xử lý – đầu ra**?
- Tên **In4Up** có phải đã là **IN → 4 → UP**? Và Home nên là chữ hay biểu tượng (mắt · tai · não · biểu tượng nhớ)?

## Decision

### D1 — Công thức chuẩn của dự án

```
g = η × λ × n × ln(γ)
```

| Biến | Nghĩa | Ở đâu trong In4Up |
|---|---|---|
| **λ** | chất lượng / xác suất tạo ra hiểu biết mới | chất tính năng + tri thức nền (`lib/knowledge/`, Tipiṭaka, IPA/CEFR) |
| **n** | lượng nỗ lực thật | giờ deep work, KnowledgeUnit được nuôi, review thật |
| **ln(γ)** | độ lớn bước nhảy | dám xóa tính năng, giúp user buông thói quen cũ |
| **η** | hiệu suất chuyển hóa nỗ lực → hiểu biết | `η = 1 − điện trở`; `η = giờ có tương tác ÷ giờ mở app` |
| **g** | người học thật sự tiến bộ | recall đúng, interval SRS đổi, trạng thái hiểu biết đổi |

`η` **bắt buộc** hiện diện vì công thức cũ ngầm giả định `η = 1`. Thực tế điện trở ăn vào `n` **trước khi** `n` thành bàn thắng.

### D2 — Gôn là bất biến, đường đi là khả biến

- **Gôn (bất biến):** "học phải đổi trạng thái hiểu biết". Đây là định nghĩa, không phải số liệu. Mọi mode, mọi tính năng phải chứng minh nó đổi trạng thái.
- **Đường đi (khả biến):** chân/đầu/lừa/chuyền ↔ 7 mode, 31 module, AI, UI, ngôn ngữ. Thay được, miễn quay về gôn.
- **Điện trở (hao phí):** có công mà không có bàn. Không phải "người dở" — mà là người giỏi đặt sai chỗ, hoặc kỹ thuật đúng dùng sai lúc.

Hệ quả quản trị: **luật thì khóa, cách thì mở** — đúng tinh thần `AGENTS.md`.

### D3 — IN → 4 → UP là kiến trúc, không phải khẩu hiệu

| Pha | Dhamma | Đầu vào/ra | Tab hiện tại |
|---|---|---|---|
| **IN** | Văn | mắt + tai mở cửa | Đọc · Nghe |
| **4** | Tư | bốn câu hỏi: là gì / nghĩa gì / dùng sao / nhớ bằng gì | Hiểu |
| **UP** | Tu | nói–viết lại, recall đúng, g tăng | Nhớ |
| *(gương)* | — | Home **không phải một pha** — nó đứng ngoài vòng, làm gương soi g | Home |

**Điều này KHÔNG đổi hành vi người dùng.** Tab Đọc/Nghe/Hiểu/Nhớ giữ nguyên. Nó chỉ là **cách đặt tên và nhóm** cho điều hướng và tài liệu.

### D4 — Home: 3 pha bằng chữ, biểu tượng đặt bên trong

Owner đúng: hình nhận ra nhanh hơn chữ **khi chỉ có một biểu tượng**. Nhưng khi phải chọn giữa 7 biểu tượng trừu tượng, hình va vào nhau và người mới không đoán được nghĩa.

Quyết định: **giảm số cửa từ 7 xuống 3** (IN · 4 · UP) bằng **chữ + 1 biểu tượng mỗi pha**; mắt/tai/não/biểu tượng nhớ trở thành **icon của từng mode bên trong pha**, nơi chỉ có 2–3 lựa chọn.

Lý do: khi số lựa chọn giảm, **cả chữ và hình đều thắng**. Đây là γ áp vào UI.

**Chưa làm:** đổi `main_shell.dart` cần ADR riêng + ảnh trước/sau + QA máy thật. ADR này chỉ chốt hướng.

### D5 — Đo η, không khoe thời gian

Ba bộ đếm tối thiểu:
1. **Giờ mở app** (tổng thời gian phiên)
2. **Giờ có tương tác** (có chạm, có trả lời, có sửa)
3. **Số lần trạng thái đổi** (KnowledgeUnit · interval SRS · điểm âm vị)

`η = (2) ÷ (1)`; `(3)` là bằng chứng không cãi được. **Nếu (3) = 0, mode đó đang tạo nhiệt** dù (1) rất đẹp.

Ước lượng ban đầu để ưu tiên (phải đo lại, không dùng làm số liệu công bố):

| Mode | η ước lượng | Ghi chú |
|---|---|---|
| Nhớ | ~78% | bằng chứng cứng: recall sai là biết ngay |
| Viết | ~65% | sản phẩm kiểm được |
| Nói | ~60% | điểm âm vị đổi |
| Đọc | ~55% | KnowledgeUnit tăng |
| Nghe | ~50% | mốc câu giữ được |
| Hiểu | ~45% | khó kiểm — cần đo |
| Xem | ~32% | **dễ thành nhiệt nhất** |

### D6 — Cách đọc g theo mode

```
g = Σ ( η_mode × n_mode ) × λ × ln(γ)
```

Mỗi mode có η riêng; **không lấy trung bình**. Gộp 7 mode thành "tổng thời gian học" là **san phẳng η** — và san phẳng η là tự lừa mình.

### D7 — Cấp bậc điều hướng: cửa vào → mode → nguồn

Trỗi trong điều hướng **không** sinh ra từ việc có nhiều lựa chọn. Nó sinh ra từ việc **hai thứ khác bản chất bị đặt cùng một tầng**.

Ba cấp, không được trộn:

| Tầng | Nội dung | Có phải nav? |
|---|---|---|
| 1 | **cửa vào** — mắt · tai · ý | **có** |
| 2 | **mode** — Đọc · Xem · Nghe · Hiểu · Nói · Viết · Nhớ | trong cửa |
| 3 | **nguồn** — PDF · Web · Ảnh/OCR · Video · Tipiṭaka | **không bao giờ** |

**Ba quy tắc rút ra:**

1. **Một mode = một đầu ra, không phải một đầu vào.** Đọc và Xem cùng cửa (mắt), cùng đầu ra (hiểu) ⇒ anh em ruột, đứng cạnh không trỗi.
2. **Cùng cấp chỉ khi cùng bản chất.** Đọc (cửa mắt) và Nhớ (cửa ý) khác bản chất ⇒ phải khác tầng.
3. **Cái gì hỗ trợ thì không làm cửa.** Chánh tấn · niệm · định là lớp nền, không phải đích đến.

### D8 — 8 chánh đạo: 3 khâu có cửa + 4 nền không cửa

Cách gom của owner trùng **tam học** (tisikkhā) — tuệ · giới · định — và cần thêm **chánh mạng**:

| Khâu | Chi | Ở In4Up | Nav |
|---|---|---|---|
| VÀO | Chánh kiến | Đọc · Xem · Nghe | 3 vòi, 2 cửa |
| XỬ LÝ | Chánh tư duy | Hiểu — 4 câu hỏi | 1 vòi, 1 cửa |
| RA | Chánh ngữ · Chánh nghiệp | Nói · Viết · Nhớ | 3 vòi, 2 cửa |
| nền | Chánh mạng | thư viện · cộng đồng · không nghiện hoá | **không cửa** |
| nền | Chánh tấn | nhịp bền · không streak ảo | **không cửa** |
| nền | Chánh niệm | Attention Score | **không cửa** |
| nền | Chánh định | một việc một lúc | **không cửa** |

**Vì sao bốn nền không làm cửa:** dựng cửa cho chúng thì người học sẽ **đứng ở cửa thay vì bước đi**. Ngoài ra **chánh mạng** phải hiện diện vì nghiện hoá (infinite scroll, streak để giữ người dùng) chính là *tà mạng* của một app học tập — nó biến người dùng thành nguồn thu thay vì người đang tu học.

**Kiểm chứng bằng bản mẫu:** `docs/visual/prototype/index.html` — đo 2 chỉ số: *số lựa chọn cùng lúc* và *số lần chạm để bắt đầu*.

**Giới hạn:** bản mẫu là HTML, không phải Flutter. Nó chứng minh **hình học**, không chứng minh hiệu năng, không thay QA máy thật.

### D9 — Bốn nền là "quạt gấp": mặc định gấp, bung khi cần

Owner chốt: bốn chi nền là **support** cho ba khâu, nên phải **gấp gọn khi không cần, bung khi cần, đặt nơi tiện** — phương trâm dự án.

**Hình dạng:** một khối accordion ngay dưới CTA chính, mặc định gấp (1 dòng "lớp nền · không phải cửa"), bung ra 4 dòng.

**Ba ràng buộc để nó không phản bội chính nó:**

| Ràng buộc | Vì sao |
|---|---|
| **Mặc định gấp** | bung sẵn = biến nó thành cửa thứ tư — đúng thứ D8 cấm |
| **Không badge, không số đỏ** | badge là cách biến nền thành cửa mà vẫn nói "tôi không phải cửa" |
| **Trạng thái nhớ nhưng KHÔNG tự bung** | tự bung = giành chú ý = phá chánh định |

> Gấp lại chính là định. Đây không phải ẩn dụ — nó là ràng buộc kỹ thuật.

### D10 — Chánh mạng là cam kết kiểm được, không phải khẩu hiệu

Bốn cam kết phải có **cổng máy**:

1. **Không infinite scroll** — mọi danh sách có điểm dừng nhìn thấy được.
2. **Không streak phạt** — bỏ một ngày không mất gì.
3. **Không thông báo gây lo** — nhắc học phải kèm nội dung.
4. **Vi phạm phải có test bắt** — cam kết không cổng là cam kết rỗng.

### D11 — An toàn dữ liệu chia bốn tầng

| Tầng | Kiểm bằng |
|---|---|
| Mất máy | export / import thử định kỳ |
| Mất app | reinstall test + đường sync |
| Mất mạng | chạy máy bay một tuần |
| Mất niềm tin | BYOK + nhật ký mạng hiển thị được |

> 🚨 **Rủi ro lớn nhất không phải hack — mà là mất máy.** Offline-first bảo vệ dữ liệu khỏi cloud nhưng **không** bảo vệ khỏi mất thiết bị. Đây là điện trở lớn nhất còn chưa được đo, và là ứng viên cho thẻ riêng.

### D12 — Gộp điều hướng của Nhớ, không gộp engine

Đo thật: ba engine độc lập **27.160 dòng** — `memory_mode` (SM-2, 9.541), `learn_by_heart` (FSRS, 10.751), `lib/knowledge/` (6.868).

**Ba đồng hồ khác nhau là trỗi ở tầng dữ liệu** — nguy hiểm hơn trỗi tầng nav vì người dùng không nhìn thấy để tránh.

**Quyết định:**

1. **Giữ** engine — SM-2 (từ vựng) và FSRS (bài kinh) khác bản chất; gộp là mất đặc tính và vi phạm golden rule #2.
2. **Một cửa** — dưới pha UP chỉ còn **một** chỗ vào ôn tập, bên trong chia hai thẻ *Từ vựng (SM-2)* / *Bài kinh (FSRS)*.
3. **Một đồng hồ** — **một** con số "đến hạn hôm nay" trên tab; chi tiết trong pha UP có nhãn engine.

**Giảm cụ thể:** 3 chế độ xem → mặc định 1 (đổi ở Cài đặt) · 5 hành động/bài → "Ôn" mặc định · **16 icon → 4** (ôn · thêm · sắp xếp · cài đặt) · 3 con số đến hạn → 1.

> Nguyên tắc: gộp **điều hướng** và **con số**, không gộp **thuật toán** và **dữ liệu**.

### D13 — Trạng thái nhớ là **gạch chân**, không phải nền

`memory_item.strength` đã có công thức quên đúng (`stage×0.4 + accuracy×0.3 + recency×0.3`, half-life theo stage). Việc cần làm là **vẽ**, không phải **tính lại**.

**Ba vùng, một kênh thị giác: gạch chân.**

```
vững        ≥ 70%   gạch mảnh, nhạt
đang phai   40–70%  gạch vừa
sắp quên    < 40%   gạch đậm
```

**Vì sao gạch chân, và vì sao tuyệt đối không đổi nền shell:**

| | Gạch chân | Nền (thêm tầng `BackgroundDarkness`) |
|---|---|---|
| Code mới | 0 — `WordColorStyle.underline` đã có, `decorationColor` đã được lái | phải thêm tầng thứ tư vào hệ 3 tầng |
| Tương phản | nền không đổi ⇒ **không cần đo lại** | 3 tầng × 5 màu tab × 5 màu phụ, có `background_darkness_test.dart` |
| Tầng nghĩa | trạng thái của **từ** | không gian của **tab** |
| Rủi ro | gạch chân có thể chồng với gạch chân ngữ pháp | trộn hai tầng ⇒ tái sinh đúng lỗi "trỗi" |

**Giải xung đột ngữ pháp:** thứ tự lượt. Bật quãng nhớ ⇒ quãng nhớ thắng, ngữ pháp tự ẩn (nó đã có cửa riêng ở Hiểu). Code đã có cờ `hasNestedUnderline` cho đúng tình huống.

> **Nền là không gian của tab. Quãng nhớ là trạng thái của từng từ.** Cho trạng thái chiếm nền = hai thứ khác tầng nằm cùng tầng.

### D14 — Một bản ghi, ba cửa (tạo lời **không** di chuyển)

"Tạo lời từ âm" **không phải** tính năng phụ để đem đi chỗ khác. Nó là **bản thể thứ hai** của cùng một nội dung:

```
ContentId.audioFingerprint(filePath, fileSize, durationMs)  →  cùng fingerprint  →  cùng một .lrc
```

Repo đã có **hai** cầu làm đúng việc này, cùng pattern:

| Cầu | Đưa gì vào Đọc |
|---|---|
| `CabinReadBridge` | `.lrc` phiên Cabin |
| `YtReadBridge` | phụ đề + audio YouTube |

Bốn bước chung: `TextProvider.loadTextFile` → `PlayerProvider.loadSong` → `RecentFilesService` → `ShellNavigationRequest.openRead()`.

**Quyết định:** tạo lời **ở lại Nghe**; thêm **một** hàm bắc cầu dùng chung để mọi bản ghi mở được ở Đọc. **Không** nhân đôi tính năng, **không** chuyển nút.

**Hệ quả cho che chữ:** `SubtitleVisibility {clear·blurred·hidden}` + 3 preset (*Song ngữ · Luyện nghe · Chép chính tả*) **đã có** trong `KaraokeSettingsSheet`. Nút chưa thiếu — nó nằm sau `Icons.tune`, hai chạm, không nhãn. Việc cần làm là **nâng lên một chạm**, không phải viết mới.

### D15 — Hiểu = 4 câu hỏi + một người để hỏi

Owner chốt: bốn câu hỏi, cộng một chỗ **trao đổi với AI về nội dung đang học**. Code đã tự viết đúng nguyên tắc:

> *"AI là **action**, không phải mode thứ ba."* — `lib/features/understand_ai/understand_ai_context.dart`

Ba hàng rào đã có: context **chỉ chứa văn bản** (không audio, không lịch sử học), cắt theo ngân sách `600 / 1200 / 1600` ký tự, và `_ContextPreviewCard` hiện **nguyên văn** trước khi gửi.

**Ràng buộc bắt buộc:** câu 4 (*nhớ bằng gì*) phải để lại **thẻ ôn**. Không có thẻ thì Hiểu là tạo nhiệt — η = 0 dù λ cao.

**Ngữ pháp** chuyển từ Đọc (nút ẩn) về Hiểu: "cấu trúc gì" là câu hỏi xử lý, không phải câu hỏi đọc. Đây là sửa **điện trở R-type**, không phải thêm tính năng.

### D16 — Luật ba lớp: che lớp **phụ** ở mọi tab, che lớp **chính** chỉ khi có kênh khác gánh

```
lớp PHỤ   = bản dịch, nghĩa, phiên âm phụ trợ   → che được ở MỌI tab
lớp CHÍNH = chữ gốc / câu đang đọc / đang nghe  → chỉ che được khi có KÊNH KHÁC gánh
```

| Tab | Che lớp phụ | Che lớp chính | Vì sao |
|---|---|---|---|
| **Đọc** | ✅ `TranslationDisplayMode` + `blurTranslations` | ❌ **không nên** | che chữ = tắt chính cái cửa; không còn kênh nào gánh |
| **Nghe** | ✅ trục «Bản dịch» | ✅ trục «Bản gốc» | tai vẫn đang gánh |
| **Hiểu** | ✅ pill `translationOverride` | ❌ **đã bị code chặn** | không còn gì để hỏi |

**Code đã viết luật này trước khi ta phát biểu nó.** `resolveUnderstandKaraokeStyle()` trong `sentence_inspector_logic.dart` (Chốt chặn #2) **luôn** ép `sourceVisibility = SubtitleVisibility.clear`:

> *"Dòng gốc LUÔN hiển thị rõ để các preset ẩn hoặc làm mờ bên Tab Nghe không bao giờ làm trống hay nhoè Tab Hiểu."*

⇒ **Không có việc gì phải làm ở đây.** Đây là quyết định **ghi nhận lại** một ràng buộc đã đúng, để lần sau không ai "cải tiến" bằng cách thêm che chữ gốc vào Đọc/Hiểu.

### D17 — Chip «Luyện nghe» ở tab Đọc đang nói sai việc nó làm

Đo trong `read_bottom_dock.dart` + `read_top_bar.dart`: chip «Luyện nghe» chỉ chạy

```dart
setTranslationDisplayMode(TranslationDisplayMode.stackedBelow);
setBlurTranslations(true);
if (!controller.autoSyncEnabled) controller.toggleAutoSync();
```

Ba dòng — **không dòng nào liên quan đến nghe**. `toggleAutoSync()` chỉ là TTS cuộn theo dòng đang đọc.

⇒ Người dùng bấm "Luyện nghe" mà **không nghe thêm gì**. Đây là **λ cao · η thấp** ở dạng nhỏ nhất: lời hứa ở nhãn, việc thật ở thân hàm.

**Quyết định:**
1. Đổi tên chip thành **«Tự dịch trước»** — đúng việc nó làm (cho xem chữ, giấu đáp án).
2. Nhường chữ «Luyện nghe» cho nơi thật sự nghe (tab Nghe, nơi có `SubtitleVisibility` + karaoke).
3. Gộp hai chip trùng (top bar + dock) về **một** — giảm thêm một lựa chọn, đúng D12.

**Không làm:** không đổi hành vi ba dòng trên. Chỉ đổi **tên** và **số chỗ xuất hiện** — sửa nhãn là việc rẻ nhất trong toàn bộ đợt này.

### D18 — Ba nấc «rõ · mờ · ẩn» thay cho bốn chỗ nói về bản dịch

Owner chốt **"CÓ nên gộp"** (2026-12-11).

Tab Đọc hiện có bốn chỗ điều khiển bản dịch; hai chip đầu **là cùng một biến** (`blurTranslations`) nhưng mang hai cái tên khác nhau:

| Chỗ | Nhãn | Thao tác |
|---|---|---|
| chip «Đọc song ngữ» | hiện bản dịch | `stackedBelow` + `blur=false` |
| chip «Luyện nghe» | **nghe** | `stackedBelow` + `blur=true` + autoSync |
| long-press nút dịch | không nhãn | toggle `blur` |
| sheet «Bố cục đọc» | Ẩn · Dưới · Cột · Trộn + switch mờ | gốc |

**Quyết định: một cụm ba nấc, ánh xạ 1:1 vào code đã có.**

| Nấc | Code | Nghĩa |
|---|---|---|
| rõ | `stackedBelow` + `blur=false` | đọc song ngữ |
| mờ | `stackedBelow` + `blur=true` | tự dịch trước |
| ẩn | `hidden` | đọc thuần ngoại ngữ |

Đây là **ba tổ hợp của hai biến đã có**, không phải ba biến mới ⇒ **gộp điều khiển**, không gộp engine (đúng D12).

**Không gộp:** `sideBySide` + `mixed8020` là **trục bố cục**, khác bản chất với "độ hiện của lớp phụ" ⇒ ở lại sheet «Bố cục đọc».

**Bất biến phải giữ (nếu không sẽ có trạng thái thứ tư không ai chọn được):**
1. Chọn `hidden` ⇒ `blurTranslations` **tự tắt**.
2. Chọn **rõ** từ trạng thái ẩn ⇒ `translationDisplayMode` về `stackedBelow`.
3. Không thêm enum thứ hai; cụm chỉ **đọc/ghi** `translationDisplayMode` + `blurTranslations`.

> Đây đúng lỗi migrate bool → trục đã gặp ở `karaoke_settings_provider` (`_resolvedTranslation`): nếu hai biến có thể lệch nhau thì sớm muộn sẽ lệch thật.

**Vị trí (owner chốt 2026-12-11): "Nên dưới."** Cụm ba nấc đặt **ngay dưới khối bản dịch**, không lên thanh trên. Lý do: nó là *trạng thái của nội dung đang đọc*, không phải *điều khiển của màn hình*; đặt dưới thì thấy được nấc nào đang bật mà không phải nhớ.

### D19 — "3 pha" là **nhãn**, không phải thanh điều hướng thứ hai

Đo thật: `enum _PrimaryTab { home, listen, read, understand, remember }` (`main_shell.dart:134`). Cả `_buildBottomNav()` lẫn `_buildSideRail()` dựng **đúng 5** mục, cùng màu `tab_palette.dart`.

Bản mẫu đầu của ADR này vẽ hàng **IN · 4 · UP** thành một thanh trên nội dung ⇒ mỗi màn hình có **hai thanh**, đúng thứ D12 cấm, và lặp lại đúng lỗi D8 với 4 nền.

**Quyết định:** 3 pha chỉ xuất hiện ở **hai nơi**:
1. **Nhãn nhỏ** dưới tiêu đề tab đang mở (`IN · Đọc`).
2. **Màn Home** như tấm gương.

Không bao giờ là thanh nút thứ hai.

| Pha | Tab | |
|---|---|---|
| IN | Đọc · Nghe (+ Xem) | vào |
| 4 | Hiểu | xử lý |
| UP | Nhớ (+ Nói · Viết) | ra |
| *ngoài vòng* | Home | **gương** |

**Bảy cửa cũ = bảy cách gọi năm chỗ:** Xem = `_listenModeIndex == 2`; Viết = `write_studio_screen.dart` trong Đọc; Nói = shadowing trong Hiểu. **Không cần xây gì mới.**

**Bỏ Home — owner chốt 2026-12-11.** Đo `home_screen.dart`: Home chỉ giữ **bốn công cụ** — tìm kiếm (`showQuickSearchSheet`) · Model AI (`SttModelSettingsScreen`) · đăng nhập (`_FirebaseAuthButton` → `AuthService().signInWithGoogle()`) · cài đặt tổng (`ShellUiSettingsScreen`).

**Bốn công cụ đó không phải một pha.** Chúng là **công cụ của vỏ máy** ⇒ không xứng một tab, không thuộc một pha ⇒ gom vào **một cửa ⚙** trên appbar, có mặt ở mọi tab.

**"Tiếp tục học" (`ContinueLearningCard`) không vào cửa** — nó không phải công cụ. Nó về đúng cửa: dải **đang dở** ở đầu tab Đọc và tab Nghe. Dữ liệu đã là thật (`PlayerProvider` / `TextProvider` / `VocabularyProvider`).

| | Trước | Sau |
|---|---|---|
| Nav | 5 tab | **4 tab** (Đọc · Nghe · Hiểu · Nhớ) |
| Công cụ | rải trong Home | **1 cửa ⚙**, mọi tab |
| "Tiếp tục học" | thẻ hero Home | dải "đang dở" đầu Đọc/Nghe |
| Mở app | → Home → bấm | → **thẳng Đọc** |

**Rủi ro còn lại:** cửa ⚙ phải dễ thấy — nếu ẩn quá, người dùng mới không tìm ra **đăng nhập** và **model**.

**Một chỗ đang lệch:** nút ⚙ hiện chỉ mở qua `handleTool('shell_ui_settings')`; muốn cửa có ở mọi tab thì ⚙ phải là **cùng một cửa**, không thêm nút thứ sáu.

**Bản mẫu đúng:** `docs/visual/prototype/shell/index.html` (4 tab thật, màu thật, bấm được cả bốn màn). `prototype/index.html` giữ làm **ví dụ về cái sai**, có banner cảnh báo.

### D20 — Từ vựng mặt bằng: **phòng · cửa · đường · lớp nền** (owner hỏi 2026-12-11)

Owner: *"Pha là nhóm như các khu nhà bếp, phòng khách, phòng ngủ. Còn cửa là lối vào, còn lại là nền là căn phòng."* — Owner đang tự dựng từ vựng; D20 là bản hiệu chỉnh để từ vựng đó **không đá nhau**.

#### Va chạm phải xử lý trước

Tài liệu cũ dùng hai chữ này **ngược nghĩa**:

| Chữ | Nghĩa cũ trong §10–§12 | Nghĩa owner đang dùng |
|---|---|---|
| **nền** | **lớp hỗ trợ** ẩn (§10 "Bốn nền — không làm cửa": chánh mạng · tấn · niệm · định) | **căn phòng** (chỗ để đứng) |

Nếu để nguyên, câu "bốn nền **không làm cửa**" và câu "bốn **phòng** là nền của app" sẽ đọc thành hai điều trái nhau. **Chốt: tách đôi.**

#### Từ vựng chốt

| Từ | Định nghĩa | Dấu hiệu nhận ra | Nút thanh dưới? | Hiện thân trong In4Up |
|---|---|---|---|---|
| **Phòng** (owner gọi "nền") | Một chỗ để đứng, làm một việc kéo dài, có **trạng thái tồn tại lâu** | Vào là có việc ngay; rời rồi quay lại vẫn đúng chỗ dở | **Có — 1 nút** | Đọc · Nghe · Hiểu · Nhớ |
| **Pha** | **Nhãn nhóm** các phòng theo mục đích | Luôn phải nói "gồm những phòng nào" | **Không bao giờ** | IN · 4 · UP |
| **Cửa** | **Lối vào** một phòng: một động từ, một lần chạm | Bấm xong là đã ở trong phòng; **không có màn hình riêng** | Không | ⚙ (tìm · model · đăng nhập · cài đặt) · Xem · Nói · Viết |
| **Đường** | **Lộ trình** nối các phòng / quay về chỗ dở | Hiện thành gợi ý, tiến trình, dải "đang dở" | Không | Đọc → Hiểu → Nhớ · "Tiếp tục học" |
| **Lớp nền** (giữ nguyên nghĩa §10) | Lớp **hỗ trợ** phủ lên mọi phòng | Ẩn/hiện được, không có đích đến | **Không** | Chánh tấn · niệm · định · mạng |
| **Phụ nền** (owner) | **Đồ nội thất** trong một phòng | Đổi tham số; đóng lại về đúng phòng cũ | Không | Che bản dịch 3 nấc · tốc độ · preset nghe |

> **Ba câu chốt:** Phòng là **nơi**. Cửa là **lối**. Pha là **nhãn**. — và chỉ **nơi** mới có nút ở thanh dưới.

#### Ba kiểu chết — phân biệt được thì sửa đúng

| Kiểu | Bản chất | Sửa |
|---|---|---|
| **Hành lang** (Home cũ) | Không phải phòng: đồ đạc duy nhất của nó là các cửa | **Xoá**; đưa cửa ra chỗ chúng phục vụ |
| **Phòng cụt** | Là phòng thật, nhưng chỉ có một cửa, không có lối đi tiếp | **Mở thêm cửa** — hoặc đưa việc lên màn hình đầu |
| **Ngõ cụt** | Là **đường** kết thúc mà không để lại ký ức | Không phải lỗi, nhưng phải **thấy** — là lý do có dải "đang dở" |

#### Phép thử một câu (dùng được cho mọi thứ về sau)

> *"Đặt nó lên thanh dưới, người dùng bấm vào rồi **làm gì tiếp**?"*
> Có việc ngay ⇒ **phòng**. Phải bấm thêm ⇒ **cửa**. Không có gì ⇒ **đừng dựng**.

#### Nơi **không** cần thanh điều hướng dưới

Màn con (chi tiết một từ/câu) · toàn màn hình (karaoke · Xem · shadowing) · sheet / phụ nền · đăng nhập · khi bàn phím mở · Home.

> **Ngoại lệ có thật:** thanh dưới của shell là một `Column` gồm **mini player** (SHELL-MINI-002) **+** thanh tab. Mini player không phải phòng thứ năm — nó là **cửa quay lại việc đang dở**, nên nằm ở thanh dưới được. Trên `DeviceClass.large`, bốn phòng chuyển thành **rail dọc** — vẫn là bảng nút, chỉ đổi hướng.

#### Hai chỗ từ vựng này chưa trả lời được (để mở, không tự quyết)

1. **"Tra từ" khi đang đọc** — là **phụ nền** (sheet trong Đọc) hay **cửa** sang một phòng Từ vựng? Quyết định này quyết định **có phòng thứ năm hay không**.
2. **Nhớ có đang là phòng cụt không?** Ôn xong, lối đi tiếp là gì? Nếu chỉ có Back ⇒ vi phạm luật "phòng phải có lối ra".

**Bản mẫu:** `docs/visual/plan/index.html` — sơ đồ mặt bằng + **máy phân loại 6 nhánh** + 13 thẻ tự kiểm (bấm được, không cần JS ngoài).


### D21 — Gương đi đâu khi Home mất: **chín khối, bốn tầng** (owner hỏi 2026-12-11)

Owner: *"Nếu không có home thì gương hồi nãy các thông số đó nằm đâu?"*

**Sửa lại một nhận định cũ:** ở D19 tôi nói Home chỉ giữ **4 công cụ**. Sai. Đo lại `home_screen.dart` (§83–175), Home có **chín khối**, và **"gương soi g" chưa hề tồn tại trong code** — `## 7. Dashboard đề xuất` là đề xuất, chưa ai dựng.

#### Chín khối Home → bốn tầng

| # | Khối Home | Đo gì | Tầng | Đi đâu sau khi bỏ Home |
|---|---|---|---|---|
| 1 | `_buildGlassHeader` — lời chào + **4 công cụ** (tìm · model · đăng nhập · cài đặt) | trạng thái vỏ máy | **Cửa** | **Cửa ⚙** (D19) — đã có |
| 2 | `ContinueLearningCard` | nội dung đang dở | **Đường** | Dải **"đang dở"** đầu **Đọc** + **Nghe** — đã có |
| 3 | `LearningGoalCard` (`dueWordCount`) | việc đến hạn | **Đường** | **Đầu Nhớ** — *cần làm* |
| 4 | `_buildAiAndQuickSuggestionRow` (I4U AI · gợi ý) | trao đổi AI | **Cửa** | **Ô AI trong Hiểu** (D15) — là cùng một chức năng |
| 5 | `AroundMeScreen` ("Sưu tầm quanh tôi") | nạp từ mới | **Cửa** | **Cửa trên appbar của Đọc** — mở sheet, không có màn riêng |
| 6 | `_buildStudioSubmodesStrip` (Viết · Nói · Xem) | — | **Cửa** | Đã nằm trong Đọc / Hiểu / Nghe (D19 "bảy cửa = năm chỗ") — **miễn là giữ được 2 chạm** |
| 7 | `FocusStreakCard` (`streak`) | nhịp bền | **Lớp nền** | **Quạt gấp** đầu **Nhớ** (§12: *"ngay dưới CTA chính, trên danh sách nội dung"*) |
| 8 | `MemoryGardenCard` | khu vườn ký ức | **Lớp nền** | **Quạt gấp** đầu Nhớ — cùng chỗ với 7 |
| 9 | `KnowledgeGraphPreview` | bản đồ hiểu biết | **Lớp nền** | **Quạt gấp** đầu Nhớ — cùng chỗ |
| 10 | FAB `_buildOmniMicrophone` | nạp tri thức nhanh | **Cửa** | **Cửa ghi trên appbar của Đọc** (cùng sheet với 5) |

> **Phát hiện chính:** bảy thứ (2–10) không cùng bản chất, nên **không có một chỗ chung** để dời tất cả. Mỗi thứ đi theo **tầng** của nó.

#### Ba câu trả lời cho "gương đi đâu"

**Chọn: Gương tan vào Nhớ.** Nhớ **đã** là cửa của vòng (UP) và **đã** chứa đúng những loại số này: `RememberWorkspaceHeader` hiện `dueCount` + `totalWords`; `RememberSanctuaryBar` hiện `wordsCount` · `reciteCount` · `soundCount`; đã có `onOpenStats` / `onOpenTimeline` / `onOpenMap`.

Lý do chọn — theo từ vựng D20:

- Gương **không có việc làm ngay** (bấm vào chỉ để *xem*) ⇒ nó không phải **phòng**, không xứng một tab.
- Gương **không phải một động từ trên nội dung** ⇒ nó cũng không phải **cửa**.
- ⇒ Nó là **lớp nền**: điều kiện của cả ba khâu, không phải một khâu. §12 đã chỉ đúng chỗ: **quạt gấp đầu Nhớ**.

**Hai điều kiện sống còn** (nếu thiếu, gương chết im):

1. **Gương phải gấp mặc định, không badge, tự nhớ trạng thái** — đúng ba ràng buộc §12. Bung sẵn là biến nó thành cửa thứ tư.
2. **"Nhớ" đổi tên thành "Tôi học được gì"** — nếu không, người dùng **không đi tìm** con số của mình ở tab ôn từ. Đây là chỗ dễ hỏng nhất: gương suy ra từ chín khối nhưng **tên tab phải hứa** đúng thứ bên trong.

#### Điều chỉnh D19

D19 nói **bỏ Home và không nhắc gì tới việc giữ số liệu tổng hợp**. Đó là **lỗ hổng**, không phải quyết định. D21 vá: *bỏ Home là bỏ **một trang**, không phải bỏ **khả năng tự thấy**.*

> **Nguyên tắc rút ra:** gương thuộc **lớp nền của một phòng**, không thuộc **phòng thứ năm**. Nhà không có phòng gương soi — gương treo ở chỗ người ta đã đứng.


### D22 — Quy hoạch: nút thắt là **cửa ra**, không phải cửa vào (2026-12-11)

Owner: *"Nhờ bạn quét qua dự án để có sự quy hoạch đúng đắn, chỉnh chu, quyết định chiều dài phát triển sau này, như phương châm."*

**Đo trên `c94fdfe` (1.40.0+45).** Số liệu đầy đủ + lệnh tái lập: `docs/strategy/QUY-HOACH.md`.

| | Số | Nghĩa |
|---|---|---|
| `lib/` | **476 069** dòng · 1 131 file | gấp ~4× test (116 976) |
| Màn hình | **68** | chỉ **4** có nút thanh dưới |
| TODO/FIXME trong `lib/` | **10** | code rất sạch |
| Màn hình mồ côi | **1** | gần như không code chết |
| Card `doing` | **97** | trong đó **86 (89 %)** có chữ "chờ" |
| Card chờ nghiệm thu máy thật | **101** | |
| Card có CI 🟢 | **158** | |
| ADR · plan · project docs | **126 · 31 · 40** | |

**Phát hiện trung tâm:** `doing` đã **mất nghĩa** — nó không còn nói "ai đó đang gõ phím" mà nói "xong rồi, chưa ai xác nhận". Đây là **cùng một lỗi** với Home, khác tầng:

| Tầng | Lỗi | Triệu chứng |
|---|---|---|
| UI | Home là phòng **không có việc làm ngay** | phải bấm thêm |
| Quy trình | `doing` là trạng thái **không có chủ** | việc phải chờ thêm |

> **Cùng một bệnh: một chỗ đứng không dẫn tới hành động.**

**Phương châm (một câu):** *"Cái này làm con số **chờ** nhỏ đi, hay làm nó to ra?"*

**Năm luật:**

1. **Đóng trước, mở sau** — tính năng mới phải trả bằng một tính năng cũ được đóng.
2. **`doing` phải có chủ** — tách `building` (có người + ngày + việc kế tiếp) và `waiting-qa`.
3. **Bề mặt mới phải trả giá** — thêm một màn hình = mất một màn hình; trần 4 cửa thanh dưới.
4. **Tài liệu phải gộp, không phải thêm** — mỗi ADR mới sửa/thay một ADR cũ, hoặc ghi rõ là lớp trên; một `TRUTH.md` ≤ 300 dòng luôn đúng.
5. **Một tuần = một vòng** — chọn một trong bốn phòng, đưa từ "gần xong" tới "đã ban"; không chuyển giữa tuần.

**Ba chặng:** **A** làm sạch dòng chảy (101 → <60 card chờ, 2–3 tuần) · **B** siết bề mặt (chốt D20/D21, gộp tài liệu, trần 20 bề mặt cấp 1) · **C** đo lại (instrument η, gương vào Nhớ).

**Không làm:** mở tính năng mới khi 101 card còn chờ · thêm màn hình để chữa phân tán · bỏ QA máy thật để "đi nhanh" · đo bằng số người dùng trước khi η ổn định.

**Rủi ro của chính quy hoạch:** chặng A thành "dọn dẹp vô tận" (đối trị: mốc 20 card đầu trong 3 ngày) · luật 1 bị dùng để cấm mọi thứ mới (đối trị: luật 1 không áp cho sửa lỗi trong bề mặt cũ) · đổi tên trạng thái mà không ai QA (đối trị: một người + một ngày mỗi tuần, ghi lịch).

**Quan hệ với các D khác:** D22 **không thay** D19–D21. Nó là **lớp trên** — trả lời "làm gì tiếp", trong khi D19–D21 trả lời "vì sao như thế". D20 (phòng/cửa) là **công cụ** để thực hiện luật 3.


### D23 — Không thêm tab "Dùng"; Nhớ là **bếp trọn** (trữ + ăn thử) (owner hỏi 2026-12-11)

Owner: *"Nhớ là lưu trữ thông tin thôi chưa phải thực sự đầu ra, như kiểu đi chợ mua âm thanh, hình ảnh, về bỏ vô hiểu để xào nấu, nêm nếm gia vị… nhớ (bỏ đồ ăn trong tủ lạnh), dùng (thực sự ăn thức ăn)."*

#### Ẩn dụ năm bước, đối chiếu code

| Bước | Trong In4Up | Trạng thái |
|---|---|---|
| 🛒 **Mua** | Đọc · Nghe · quét sách · YouTube | đã có |
| 🍳 **Nấu** | Hiểu — 4 câu hỏi · ngữ pháp · AI | đã có |
| 🧊 **Trữ** | Nhớ — lịch ôn · SM-2 · Vườn nhớ | đã có |
| 🍽 **Ăn** | Nói · Viết · đọc lên | **đã có, nhưng rải rác và không nối** |
| 🫙 Ủ men | thời gian · quên rồi nhớ lại | ngoài app |

#### Chỗ ẩn dụ chưa khớp: "Nhớ" không phải chỉ là tủ lạnh

Đo `lib/screens/memory_mode/` + `lib/features/learn_by_heart/`: Nhớ đang làm **năm** việc, và **hai trong số đó không phải trữ**:

| Trong Nhớ | Thực chất | Theo ẩn dụ |
|---|---|---|
| Vườn nhớ · SM-2 · lịch ôn | tính lúc nào gặp lại | 🧊 trữ — đúng |
| `ActiveRecallScreen` | bắt tự nhớ lại | 🍽 **ăn thử** |
| `VoiceRecitationService` → `accuracyPercent` | đọc lên, **máy chấm điểm** | 🍽 **đầu ra được đo** |
| Bản đồ từ · tam giác · Venn | nhìn cấu trúc | 🗺 bày biện |
| Thư viện chung | kho nguyên liệu dùng chung | 🛒 chợ |

#### Đã có đầu ra, nhưng không nối

- `ShadowingResult.overallScore` — chấm từng từ, phân tích âm học, lưu lịch sử. Nằm ở **Nghe → Nói** (`main_shell.dart:2533`).
- `VoiceRecitationService.accuracyPercent` — chấm đọc lên. Nằm trong **Nhớ** (`learn_by_heart`).
- `WriteStudioScreen` (3 119 dòng) — nằm trong **Đọc** (`main_shell.dart:2578`).
- `LearningActivityKind` có `shadowing` nhưng **không có** `output`/`production`.
- `saveShadowingResult` (`shadowing_provider.dart:638`) chỉ ghi lịch sử — **không** tạo mục ôn, **không** vào SM-2.

⇒ Shadowing chấm điểm rồi **kết quả không quay lại chỗ ôn**. Đây là rò rỉ dữ liệu học, không phải thiếu tính năng.

#### Ba phương án

| | Phương án | Phán |
|---|---|---|
| ① | Thêm tab "Dùng" (5 tab) | ❌ vừa giảm 5→4 (D19); "Dùng" phải mượn Nói từ Nghe + Viết từ Đọc ⇒ **không có nội dung riêng** = tab rỗng |
| ② | Đổi tên Nhớ → "Dùng" | ❌ mất chữ "nhớ" trong khi Nhớ **là** nơi lịch ôn chạy |
| ③ | **Nhớ = bếp trọn: 3 tầng ăn thử / trữ / xem** | ✅ không thêm tab; vá đúng "phòng cụt" của D20; đầu ra quay về lịch ôn |

**Chọn ③.** Nhớ hiện **là phòng cụt** (D20: vào, ôn xong, không có lối đi tiếp). Phòng cụt phải **mở thêm cửa**, không phải dựng phòng mới bên cạnh. Cửa còn thiếu chính là "ăn thử" — và dữ liệu đã có sẵn, chỉ chưa nối.

#### Điều này trả lời luôn ba câu đang treo

| Câu treo | Lời giải |
|---|---|
| Tên tab: "Tôi học được gì" / "Nhớ" / "Thành quả" | Giữ **"Nhớ"** làm tên; triết lý nằm ở **tầng**, không ở nhãn tab |
| "Tra từ" là sheet hay phòng thứ năm? | **Sheet** — động từ trên chữ đang đọc ⇒ **không có phòng thứ năm** |
| Nhớ có phải phòng cụt? | **Có** — và ③ vá đúng chỗ đó |

#### Mindmap — dùng cái đã có

- `knowledge_graph_screen.dart` + `knowledge_graph_layout.dart` + `KnowledgeGraphPreview` **đã tồn tại** nhưng là **đồ thị từ vựng**, không phải cây chủ đề → chi tiết.
- **Không xây mới**: thêm **kiểu bố cục** "chủ đề → nhánh → mục" vào đồ thị sẵn có.
- **Ôn ngay trên mindmap** (owner) là ý đúng nhất: hiện đồ thị chỉ đọc (`onTap` chọn nút + TTS). Nối nút ↔ mục Nhớ ⇒ đúng tinh thần ③.
- **Ảnh để nhớ**: đã có `vocab_image` · `visual` (linh vật 2D/3D) · flashcard ảnh từ Thư viện chung ⇒ chỉ cần cho **gắn ảnh vào nút**, không xây hệ ảnh thứ hai.
- **Mindmap làm nền cho Nhớ**: đúng — nhưng là **đồ nội thất** (D20), tầng thứ ba của Nhớ, không phải tab.

#### Thư viện chung — vấn đề ngay bây giờ

`GLIB-001…008` đều **✅ done** (pack core · download manager · catalog Firestore · UI browse · import Vườn nhớ · wizard đóng góp · admin · 22 pack seed). Nhưng **cửa vào duy nhất** là `handleTool('great_library')` (`main_shell.dart:2160`), và tool đó chỉ nằm trong menu của **Home** và **Nhớ** (`main_shell.dart:1594-1640`).

> **Home sắp bỏ (D19) ⇒ Thư viện chung sẽ mất một nửa cửa vào ngay trong đợt dọn dẹp.** Phải đưa nó về **tầng "mua thêm" của Nhớ** cùng lúc với việc bỏ Home.

**Bản mẫu:** `docs/visual/use/index.html` — ẩn dụ bếp đối chiếu code, ba phương án, hai điện thoại so sánh 5 tab vs Nhớ trọn.


### D24 — Tách `doing` → `doing` + `waiting` (owner duyệt 2026-12-11)

Owner: *"Có hãy tách."*

**Vấn đề đo được:** 99 card `🔨 doing`, trong đó **82 ô trạng thái đã tự ghi "chờ …"** và **93 ô có "chờ/còn/cần/chưa"**. Chỉ 6 ô mơ hồ. Nghĩa là `doing` **không nói được** "ai đang làm gì".

**Đã làm (không chỉ ghi lý thuyết):**

| Việc | Kết quả |
|---|---|
| Thêm emoji `⏳` = `waiting` (chờ QA) | `tool/kanban_index.py` · `tool/refresh_readme_stats.py` |
| Sửa phép phân loại | chọn marker **xuất hiện sớm nhất** trong ô, không theo thứ tự mảng |
| Đổi trạng thái có bằng chứng | **94 thẻ** bằng script (`ô có "chờ"`) + **34 thẻ** bằng tay (ô dùng "còn", "CI xanh", mơ hồ) |
| Cập nhật README/VI + mục lục | cả hai cổng xanh |

**Kết quả đo lại:**

| | Trước | Sau |
|---|---|---|
| 🔨 đang xây | **99** | **15** |
| ⏳ chờ QA | 0 | **104** |
| ✅ done | 153 | 153 |
| Card chờ nghiệm thu máy thật | 101 | 101 |

> **Nút thắt hiện ra ở đúng chỗ nó nằm: không phải code, mà là nghiệm thu trên máy thật.** 15 việc đang chạy là con số lành mạnh cho một người; 104 việc chờ QA là con số không lành mạnh — và giờ nó **có tên riêng**, nên không thể lẫn với "đang làm".

**Luật mới (GOVERNANCE §3b):** một card chỉ được `🔨 doing` nếu có *người + việc kế tiếp cụ thể*. Ô trạng thái bắt đầu bằng "code xong / CI xanh / đã merge / chờ…" ⇒ **phải** là `⏳ waiting`.

**Không đụng:** không xoá card nào, không đổi ID, không đổi trạng thái ✅/📋/🚫. Chỉ tách 🔨 thành hai.


### D25 — Tài liệu: ba loại, một chỉ mục, không thêm ADR mà không thay ADR (2026-12-11)

Owner: *"Tôi cũng thấy tài liệu phân mảnh, các file dự án đang nằm ngoài chưa có thư mục. Tài liệu hay chưa được phân loại, để tận dụng khi cần."*

**Đo trên `c94fdfe`:**

| | Số | Nghĩa |
|---|---|---|
| Tài liệu tổng | **350** file | |
| File `.md` **nằm trực tiếp trong `docs/`** (không thư mục) | **36** | đây là phần "phân mảnh" |
| `docs/README.md` | **không có** | không có cửa vào |
| ADR | **126** file | |
| **Số ADR bị dùng 2–3 lần** | **23 số** (dư **25** file) | trích `ADR-0005` **không biết trỏ về đâu** |
| `docs/Bangiao/` | 37 file | bàn giao cũ, không đọc |

#### Ba loại tài liệu — mỗi file chỉ được ở MỘT loại

| Loại | Tuổi thọ | Ở đâu |
|---|---|---|
| **Sự thật** (KANBAN · GOVERNANCE · QUY-HOACH) | sống, luôn cập nhật | gốc |
| **Quyết định** (ADR) | đóng băng, không sửa | `docs/adr/` |
| **Vết** (audit · bàn giao · mail) | chết sau 30 ngày | `docs/Bangiao/` · `docs/reports/` |

#### Đã làm

- **`docs/adr/INDEX.md`** + **`tool/gen_adr_index.py`** — bảng số → file, đánh dấu ⚠️ số trùng, `--check` để làm cổng.
- **`.github/workflows/docs_stats_guard.yml`** — thêm bước `Check ADR index`; ADR mới không sinh lại chỉ mục ⇒ CI đỏ.
- **`docs/tai-lieu/BAN-DO.md`** — bản đồ: ba câu (xong chưa · vì sao · làm gì tiếp), phân loại **36 file lạc** thành **8 giữ · 20 dời `plans/` · 8 dời `Bangiao/`**.

#### Đã dời: 35 file khỏi gốc repo (2026-12-11, sau khi owner báo)

Owner: *"Các file prompt cũng nằm ở ngoài cùng, không có chứa trong thư mục nào."*

| | Trước | Sau |
|---|---|---|
| Gốc repo | **38** file `.md` (32 `PROMPT_*`) | **3**: `README.md` · `README.vi.md` · `AGENTS.md` |
| Prompt | gốc repo | **`docs/prompts/`** (35 file: 25 `AGENT` · 6 `COUNCIL` · 1 `DEV` · 3 tài liệu) |

**Chỗ mấu chốt — hai quy ước tên phải tách:**

| Tên | Là gì | `ma_viec_guard.py` kiểm? | Chỗ |
|---|---|---|---|
| `PROMPT-<mã>-<ngày>.md` | **lệnh đang chạy** — mỗi khối `# <MÃ> —` phải có `**Mã việc:**` | ✅ | `docs/Bangiao/` |
| `PROMPT_AGENT_<việc>.md` | **bản giao việc cũ** | ❌ | **`docs/prompts/`** |

> Nếu dời 32 prompt cũ vào `docs/Bangiao/` thì guard **đỏ ngay** — chúng **không có** dòng `**Mã việc:**`. Đã kiểm trước khi dời.

**Đo sau khi dời:** 10 prompt còn sống (mã việc `⏳`/`🔨`) · 3 đã chết (`✅ done`) · 19 không rõ mã.
**11 file** phải sửa tham chiếu (ADR-0008/0010/0099, GOVERNANCE, PLAN-047/054/062/064, KANBAN).
**4 cổng** vẫn xanh: `ma_viec_guard` · `kanban_index` · `refresh_readme_stats` · `gen_adr_index`.

**Luật rút ra:** trích bằng **đường dẫn đầy đủ**, không trích trần — dời 35 file đã phải vá 11 chỗ.

#### Đề xuất (chờ owner duyệt, vì đổi đường dẫn)

1. Dời 20 file → `docs/plans/`; 8 file → `docs/Bangiao/`. `docs/` còn **8 file `.md`**.
2. Thêm `README.md` mục lục cho mỗi `docs/*/`.
3. `TRUTH.md` ≤ 300 dòng (D22 luật 4) — chưa làm.

> **Không gộp 126 ADR thành một file.** Chúng là quyết định đã đóng băng; gộp là viết lại lịch sử.

**Bản đọc:** `docs/visual/docs-map/index.html`


### D26 — QA: 65/104 card tự động được, 39 card phải có máy thật (2026-12-11)

Owner: *"Có cách nào để test thay tôi bằng giả lập hay máy thật tự động không? Do tôi chưa có thời gian cập nhật chứ nhiều cái đã done."*

**Đo trên `c94fdfe`:**

| | Số |
|---|---|
| File test | **575** |
| File dùng `testWidgets` | **106** |
| File **không** dùng widget test (logic thuần) | **470** |
| **File golden `.png`** | **0** ← chỗ thiếu lớn nhất |
| Workflow CI | **22** |
| Card chờ nghiệm thu máy thật | **101** (nay **104** `⏳`) |
| Sandbox agent có Flutter SDK | **không** ⇒ mọi thẻ đều thành "chờ máy" |

#### Bốn tầng, chỉ hai tầng tự động được ngay

| Tầng | Tự động? | Phủ được |
|---|---|---|
| Logic thuần | ✅ đã có (470 file) | đã xong |
| Widget test | ✅ đã có (106 file) | **~35 card** |
| **Golden test** | ⚠️ **thiếu hoàn toàn** | **~30 card** nếu thêm |
| Thiết bị thật (audio · quyền · pin · cảm giác) | ❌ không thể | **~39 card** |

> **Kết luận:** **~65/104** card tự động được; **39** phải có máy thật.

#### Ba việc, theo thứ tự

1. **8 golden test** (4 tab × 320px/1200px) — 1–2 ngày. Đóng luôn `WIN-SHELL-001` + `NARROW-OVERFLOW-001`, và chặn mọi lỗi bố cục về sau.
2. **Luật:** card vào `⏳` phải kèm test chứng minh điều kiện nghiệm thu — **hoặc** ghi rõ vì sao không thể (audio/quyền).
3. **Buổi QA 45 phút/tuần**, chỉ cho 39 card không tự động được ⇒ **5 tuần** là sạch.

#### Về "nhiều cái đã done mà chưa cập nhật"

Đây là điều **quan trọng nhất**. Nếu nhiều card `⏳` **thật ra đã done** thì 104 **không phải nút thắt**, chỉ là **sổ sách chậm**. Cách phân biệt rẻ nhất: script đối chiếu mỗi card `⏳` với (a) có test? (b) test xanh trên `main`? (c) có commit/PR merge? ⇒ in ba nhóm **"chắc done" / "cần bấm thử" / "chắc chưa done"**. Buổi QA chỉ xử nhóm giữa.

> Đây là **tự động hoá việc cập nhật sổ sách** — không phải test thay owner, mà là **báo cáo thay owner**.

**Bản đọc:** `docs/visual/test-auto/index.html` · nguồn `docs/strategy/TEST-TU-DONG.md`


### D27 — Quản lý việc: **đã có quyết định đúng**, chỉ cần dùng nó (2026-12-11)

Owner: *"Trước check bên Linear rất tiện, nhưng nay nó hết cho mở thêm issue, nên đang xem quản lý qua Notion (kết nối Arena AI) hay GitHub."*

**ADR-0087 đã chốt từ 2026-08-21:** *"GitHub Issues là CỬA VÀO, `KANBAN.md` là SỔ CÁI; Linear chỉ còn để đọc."* Lý do: Linear chạm trần **250 issue/workspace** — lỗi `usage limit exceeded` **7 lần liên tiếp** (2026-12-04→05).

**Đo lại 2026-12-11 — quyết định đó vẫn đúng:**

| Kiểm tra | Kết quả |
|---|---|
| Token agent trên GitHub | ✅ Pabhassaracitto, đủ quyền tạo/sửa/comment/label/đóng |
| Issue mở | **1** (`#354`) |
| Issue đóng | **11** |
| Link Linear còn sót trong KANBAN | **52** (41 issue duy nhất) — **link chết** |
| Card KANBAN | **319** |

#### Ba tầng, một chiều

```
GitHub Issues   →  cửa vào (thả ý, từ điện thoại)
KANBAN.md       →  sổ cái (sự thật duy nhất, trong git, có cổng CI)
README/preview  →  để ĐỌC (không sửa)
```

**Không nên đặt Notion làm sổ cái:** sự thật sẽ nằm **2 nơi** (đúng bệnh với Linear), **không nằm trong git**, **không có cổng CI** (hai cổng hiện chỉ đọc file trong repo), và agent phải qua connector thay vì `grep` 0,1 giây.

**Notion được phép** dưới đúng một dạng: đồng bộ **một chiều** `KANBAN.md → Notion` để đọc trên điện thoại. **Không có chiều ngược**, nên không thể lệch.

#### Việc cụ thể

1. Xử **52 link Linear chết** → thay `GitHub #n` hoặc bỏ link giữ mã `IN4-nn`.
2. `.github/ISSUE_TEMPLATE/` — mẫu ngắn: *loại · tab nào · cách nghiệm thu* để thả ý từ điện thoại trong 20 giây.
3. Agent quét issue mở mỗi phiên → tạo card KANBAN, gắn `GitHub #n` hai chiều; đóng issue khi card `✅`.
4. (tuỳ chọn) `tool/kanban_to_notion.py` — **chỉ đọc**.

> **Điểm quan trọng:** cần **dùng cái đã có**, không mua chợ mới. **1 issue mở trên 319 card** là dấu hiệu cửa vào bị bỏ không — không phải thiếu công cụ.

**Bản đọc:** `docs/visual/tracker/index.html` · nguồn `docs/strategy/QUAN-LY-VIEC.md`



## Consequences

**Được:**
- Mọi quyết định sản phẩm có một câu hỏi chung: *"cái này đổi trạng thái hiểu biết hay chỉ tạo nhiệt?"*
- Đòn bẩy rẻ nhất lộ ra: **giảm điện trở** rẻ hơn **tăng n** rất nhiều, mà η nhân thẳng vào g.
- Chữ và hình trong UI không còn đối kháng — cùng thắng khi số cửa giảm.
- Tên app (In4Up) và triết lý (Văn–Tư–Tu) trùng khớp, không cần giải thích hai lần.

**Mất / rủi ro:**
- Thêm một chỉ số (η) phải định nghĩa và đo — nếu đo sai sẽ thành KPI giả mới.
- Giảm 7 → 3 cửa là thay đổi nhận diện; cần ảnh trước/sau + QA máy thật + 8 locale.
- Dễ bị dùng làm khẩu hiệu marketing thay vì ràng buộc kỹ thuật. Đối trị: **thẻ KANBAN phải trỏ về D1–D6**, không trích dẫn chung chung.

**Không đổi:**
- Không đụng UltraTimeStretch C++ FFI / `lib/ffi/`.
- Không gộp 3 skill SM-2 Hiểu–Nghe–Đọc thành một điểm.
- Vẫn giữ reopen-at-source (PDF page/rect · Web url/scroll · Audio timestamp).
- Locale ≠ vi ⇒ chrome UI không hiện tiếng Việt.
- ADR này là **điều hướng**, không phải điểm số. Gộp **điều hướng** ≠ gộp **điểm**.

## Alternatives considered

1. **Giữ công thức 3 biến, bỏ η.** Từ chối: mất khả năng giải thích vì sao 117 thẻ in-flight làm g giảm dù n rất lớn.
2. **7 biểu tượng thuần (mắt/tai/não/…).** Từ chối: 7 hình trừu tượng dễ lẫn hơn 7 chữ; vi phạm HIG (icon phải có nhãn); người mới không đoán được.
3. **Giữ nguyên 5 tab chữ, không nhóm pha.** Từ chối: không dạy được vòng Văn–Tư–Tu; 5 cửa ngang hàng = 5 lần phân vân.
4. **Đổi ngay `main_shell.dart` trong ADR này.** Từ chối: vi phạm golden rule (thay đổi kiến trúc cần ADR riêng + QA). Tách thành thẻ `NOBEL-UI-001`.

## Verification (khi owner duyệt)

- [x] 3 thẻ KANBAN (`NOBEL-ETA-001`, `NOBEL-RES-001`, `NOBEL-UI-001`) xuất hiện trong bảng Tổng quan với trạng thái `proposed`.
- [x] Bản mẫu bấm thử dựng xong: `docs/visual/prototype/index.html` (D7 + D8).
- [x] Owner duyệt D7/D8/D9 (3 pha · quạt gấp).
- [x] Owner duyệt D12 trước khi mở thẻ gộp Nhớ (16 icon → 4).
- [x] Owner duyệt D13 (gạch chân, không đổi nền shell) — 2026-12-11.
- [x] Owner duyệt D15 (Hiểu = 4 câu hỏi + trao đổi AI) — 2026-12-11.
- [x] Bản mẫu 3 tab bấm thử: `docs/visual/prototype/tabs/index.html` (đã dựng, có công tắc lớp phụ ở Đọc).
- [x] D16 ghi nhận luật ba lớp — **code đã đúng sẵn**, không có việc phải làm.
- [x] D17 owner duyệt — gộp luôn thành cụm ba nấc (D18) thay vì chỉ đổi tên.
- [x] D18 owner chốt «CÓ nên gộp» — 4 chỗ → 1 cụm 3 nấc + sheet cho trường hợp hiếm.
- [ ] QA máy thật: 3 mức gạch chân đọc được trên nền tối (đo `decoration` vs background).
- [x] D19 — bản mẫu shell **4 tab** dựng đúng màu/thứ tự thật (`prototype/shell/`); bản 3 pha cũ được đánh dấu là ví dụ sai.
- [x] D20 — từ vựng mặt bằng chốt + tách khỏi nghĩa cũ của "nền"; bản mẫu `plan/` có máy phân loại 6 nhánh.
- [ ] D20 hai câu mở: "tra từ" là sheet hay phòng thứ năm · "Nhớ" có lối ra nào ngoài Back.
- [x] D21 — gương/vitamin số liệu: chín khối Home phân vào 4 tầng; gương tan vào **quạt gấp đầu Nhớ**; đổi tên tab **"Tôi học được gì"** (kèm bản mẫu `mirror/`).
- [ ] D21 — chưa quyết: bản mẫu `mirror/` thử tên **"Tôi học được gì"** vs giữ **"Nhớ"** (cần owner chọn).
- [x] D22 — quét repo, chốt phương châm + 5 luật + 3 chặng; số liệu đo trên `c94fdfe`, lệnh tái lập trong `docs/strategy/QUY-HOACH.md`.
- [ ] D22 — chưa làm: tách `doing` → `building`/`waiting-qa` trong KANBAN (chờ owner đồng ý đổi mô hình trạng thái).
- [x] D23 — chốt **không thêm tab "Dùng"**; Nhớ = 3 tầng (ăn thử · trữ · xem); trả lời luôn tên tab ("Nhớ") + "tra từ" (sheet ⇒ không có phòng 5).
- [x] D27 — quản lý việc: xác nhận ADR-0087 còn đúng (GitHub = cửa vào, KANBAN = sổ cái); Notion **không** làm sổ cái; đo 1 issue mở / 52 link Linear chết.
- [ ] D27 — chưa làm: xử 52 link Linear chết · `ISSUE_TEMPLATE` · agent quét issue mỗi phiên.
- [x] D28 — **dời 26 file `.md` khỏi `docs/` gốc** (13 `plans/` · 6 `design/` · 4 `great_library/` · 2 `reports/` · 1 `Bangiao/`) + `docs/soundlist_ci_workflow.yml` → `docs/ci/`; `docs/` gốc **36 → 10**, **0 file lẻ**; vá ~100 tham chiếu trong 30 file. **10 file không dời được**: 9 vì *file nam châm* trói đường dẫn (`README` · `GOVERNANCE` · `pubspec.yaml` · `AGENTS` · `lib/`), 1 vì **ADR-0036 trích bằng link** (append-only). Chi tiết: `docs/tai-lieu/BAN-DO.md` §1.
- [x] D28 — **dọn 52 link Linear chết**: `52 → 0` trong KANBAN (repo còn 4: 2 mẫu cú pháp · 1 link project · 1 trong ADR-0033 append-only). **Nguyên nhân đo được:** Linear đổi team key **`IN4` → `PSRC`, số giữ nguyên** (`IN4-17`→`PSRC-17`, `IN4-78`→`PSRC-78`). Thay link bằng **mã việc** — không đoán URL mới.
- [x] D28 — **`tool/qa_phan_loai.py`** (D26 ④): 104 card ⏳ → **A 48 chắc done · B 45 cần bấm · C 11 không dấu vết**; khối "chờ nghiệm thu máy thật" 101 → **A 48 · B 24 · C 29**. Phát hiện: **tiêu đề khối đó ghi "code/CI xong" nhưng 29 card không có dấu vết**. Chi tiết + hai lỗi tự mắc: `docs/strategy/PHAN-LOAI-CARD.md`.
- [x] D29 — **ĐÍNH CHÍNH `_exp` (HUB thẩm định 2026-12-11, kiểm lại độc lập):** luận điểm *"quãng nhớ đã có, sửa không cần thuật toán mới"* **đúng một nửa**. `strength` có thật, nhưng **hàm mũ bên dưới nó sai**: `_exp` (`memory_item.dart:116-125`) là chuỗi Taylor 10 số hạng, sai **80,3× ở 7 half-life**; với `stage=bloom`, từ bỏ **365 ngày** ra `0,970` ("vững") trong khi đúng là `0,670` ("đang phai"). ⇒ **Phải sửa hàm mũ TRƯỚC khi vẽ.** Cộng hai lỗi nữa: ngưỡng tuyệt đối 0,70 khiến **2/6 stage (seed trần 0,60 · sprout 0,68) không bao giờ lên xanh**; và `totalReviews == 0` trả `0.0` ⇒ **từ mới hiện ĐỎ y như từ đã quên**. Prompt v2: `docs/Bangiao/PROMPT-READ-RECALL-2026-12-11.md`.
- [x] D29b — **TÁCH HAI THƯ (v3, 2026-12-11):** **Thư A** = `READ-RECALL-EXP-001` (sửa `_exp`, độc lập, **giao được ngay**) · **Thư B** = `READ-RECALL-001` (vẽ, **chờ chốt B0**). Giao B khi A chưa xanh = vẽ tín hiệu sai.
- [x] D29c — **LỖI THIẾT KẾ #4 — "chuẩn hoá theo trần" KHÔNG cứu được:** `stage` chỉ tụt khi `markIncorrect()` chạy (`memory_item.dart:180`), **không có** cơ chế hạ stage theo thời gian; `accuracy` chỉ đổi khi có lần ôn. ⇒ `0,4×stage + 0,3×accuracy` là **HẰNG SỐ** khi từ trôi thời gian, chỉ `recency` (0,3) cử động. Đo: `bloom` acc=1 → 365 ngày `0,7001`, 3650 ngày `0,7000` — **vẫn "vững"**. Sàn/trần các stage: seed 0,500 · sprout 0,559 · tree 0,605 · branch 0,643 · bud 0,674 · bloom 0,700 ⇒ **không stage nào đi qua đủ 3 vùng**. Đây là **sai đơn vị đo**, không phải lỗi ngưỡng.
- [x] D29e — **HUB ĐÃ CẤP VIỆC A:** **`VOCAB-EXP-001`** (THƯ-11, commit `1756b63`, 📋 proposed). Thẩm định chạy trên **đúng cây HUB** (`git worktree`): kiểm thư **đạt**, cổng mã **0 ĐỎ**, README lệch **đúng như HUB khai**. Mã `READ-RECALL-EXP-001` tôi từng đề xuất **là mã chết** — bỏ khỏi mọi tài liệu.
- [x] D29f — **LỖI #6 — chuẩn hoá Unicode, đính chính LẦN BỐN:** `normalize()` **không có** trong Dart core ⇒ prompt v1–v3 không biên dịch. `composeNfc` (`:311`, 251 cặp) đo bằng `tool/do_nfc_viet.py` trên **76 đầu vào**: **(1) 14 ca canonical-reordering lệch NFC thật** · **(2) 16 cặp hai-dấu-cùng-ccc là chính sách**. Bảng ĐÃ có đủ 10 cặp `ơ`/`ư` (`:275–284`) — khai "thiếu" của tôi SAI. Gốc: **mũ/trăng/huyền/sắc/ngã/hỏi ccc = 230** ⇒ Unicode không sắp lại ⇒ hai thứ tự đều hợp lệ; bảng chỉ có "biến âm trước". Năm lần khai sai của tôi: (1) "NFC/NFD ra hai khoá" (2) "4 tổ hợp" (3) "gọi hai lượt là đủ" (4) "30/75" (5) "9×5×2=75" (phép nhân ra 90). **KHÔNG CHỐT phương án** — A/B/C chưa được duyệt; khuyến nghị của tôi là **B (cục bộ)**, chờ quyết định của owner. Đo bằng `tool/do_nfc_viet.py`: **76 đầu vào · 14 lệch · 16 cặp chính sách**. **Chưa sửa `lib/` ⇒ KHÔNG có "0/75" để báo** — con số đó của script cũ đã rút. Không thêm dependency. **Đính chính lần năm:** **không phải NFC** — `NFC(e\u0301\u0302)='é\u0302'` ≠ `ế`; hai thứ tự **không** tương đương chuẩn tắc. Là **chính sách so khớp tiếng Việt** (hữu hạn, đổi cách so khớp, ảnh hưởng shadowing). Chưa vào `lib/`, chưa test Dart.
- [x] **D29g — OWNER DUYỆT ① `recency`** (2026-12-11): tô gạch chân theo `exp(−0,693 × giờ / halfLife)`. Lý do: 6/6 stage đi qua đủ 3 vùng · trả lời đúng câu người đọc hỏi · không đổi `0,4/0,3/0,3`. Mất: không tính `accuracy` trên gạch chân (vẫn còn trong tab Nhớ + `WordMiniPop`). ② `0,5/0,5` bị loại: từ vừa ôn luôn xanh (acc=0,4 vẫn 0,70 = "vững").
- [ ] **CHỜ OWNER CHỐT** — chọn thang tín hiệu: **①`recency`** (6/6 stage đi qua đủ 3 vùng; mất: không phản ánh `accuracy`) · **②`0,5×recency + 0,5×accuracy`** (vẫn kẹt sàn, nhẹ hơn) · **③stage tự tụt theo thời gian** (đúng tâm lý nhất nhưng đổi cả tab Nhớ ⇒ ADR riêng).
- [x] D29d — **LỖI #5 — nút "Thêm vào Nhớ" vô dụng:** `MemoryController.addWord` chặn trùng (`:204-209`) ⇒ từ đã có mà `totalReviews == 0` bấm nút ⇒ `false`, **không gì xảy ra**. Phải dùng **"Ôn từ này ngay"**; `startReview` chưa nhận `id` ⇒ thêm tham số optional `onlyWord` + test 4 mode cũ.
- [ ] D29 — chưa làm: sửa `_exp` → `math.exp`; test 7 half-life và `strength` 10 half-life = **`0,700293`** (không phải `0,60`).
- [ ] D28 — chưa làm: 3 file lạc ở gốc (`build.yml` · `build_final_complete_fixed.yml` · `replace_dropdown.py`) — **chờ owner quyết xoá**; `generate_arbs.py` đề nghị **giữ** (guard tự thân).
- [x] D28 — **ĐÍNH CHÍNH (2026-12-11):** lần vá đầu đã sửa **8 file append-only** (`docs/adr/0003` · `0008` · `0013` · `0021` · `0036` · `0082` · `0084` · `docs/project/PLAN.md`) để cập nhật đường dẫn sau khi dời file. `tool/nam_cham_guard.py --ci` bắt **13 ĐỎ**. **Đã phục hồi nguyên văn** 8 file và ghi đính chính ở đây thay vì sửa hồ sơ đóng băng. **Luật rút ra:** dời file mà ADR/PLAN có trích thì **phải để đường dẫn cũ trong hồ sơ đó** (nó là ảnh chụp thời điểm) và **ghi ánh xạ cũ→mới một chỗ**; vá hồ sơ đóng băng là phá lịch sử, kể cả khi bản vá "đúng".
- [ ] D28 — chưa làm: sửa tiêu đề khối KANBAN "chờ nghiệm thu máy thật" (nói sai mức hoàn thành); đóng 48 card nhóm A.
- [x] D26 — QA tự động: đo 575 test/106 widget/0 golden; ước tính **65/104 card tự động được, 39 cần máy thật**; đề xuất 8 golden test + luật "card ⏳ phải có test".
- [ ] D26 — chưa làm: 8 golden test · `tool/qa_pass.py` (ghi QA bằng 1 lệnh) · script "chắc done / cần bấm thử".
- [x] D25 — chỉ mục ADR (`INDEX.md` + `gen_adr_index.py` + cổng CI) · bản đồ tài liệu (`docs/tai-lieu/BAN-DO.md`) · phát hiện **23 số ADR trùng**, **36 file .md lạc**.
- [ ] D25 — chưa dời file (chờ owner): 20 → `docs/plans/`, 8 → `docs/Bangiao/`; chưa viết `TRUTH.md`.
- [x] D24 — tách `doing` → `doing` + `waiting` (owner duyệt): 99 → **15 doing + 104 waiting**; hai tool cùng phép đếm; GOVERNANCE §3b; README/VI đồng bộ.
- [ ] D23 — chưa code: nối `ShadowingResult` → lịch ôn · đưa Thư viện chung về tầng "mua thêm" của Nhớ **cùng lúc bỏ Home** · mindmap thêm kiểu bố cục chủ đề→chi tiết + chạm để ôn.
- [ ] Thẻ mới cho D11 (an toàn dữ liệu 4 tầng) — **chưa tạo**, chờ owner chốt ưu tiên.
- [ ] `python3 tool/kanban_index.py --check` xanh.
- [ ] `η` định nghĩa ở D5 khớp với số liệu thật khi đo (không dùng con số ước lượng để công bố).
- [ ] Không có thay đổi nào trong `lib/`, `test/`, `packages/` từ ADR này.
